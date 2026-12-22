import 'package:auto_route/auto_route.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/playlists/models/playlist.dart';
import 'package:flickloft/playlists/views/components/playlist_in_list.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/search/models/search_type.dart';
import 'package:flickloft/utils/models/paginated_list.dart';
import 'package:flickloft/utils/views/components/placeholders.dart';
import 'package:flickloft/utils/views/tv/components/tv_button.dart';
import 'package:flickloft/utils/views/tv/components/tv_horizontal_item_list.dart';
import 'package:flickloft/utils/views/tv/components/tv_horizontal_paginated_list.dart';
import 'package:flickloft/utils/views/tv/components/tv_overscan.dart';
import 'package:flickloft/utils/views/tv/components/tv_text_field.dart';

import '../../../../channels/models/channel.dart';
import '../../../../globals.dart';
import '../../../../settings/states/settings.dart';
import '../../../states/search.dart';
import '../../../states/tv_search.dart';
import '../../screens/search.dart';

@RoutePage()
class TvSearchScreen extends StatelessWidget {
  const TvSearchScreen({super.key});

  Widget buildSuggestion(
    BuildContext context,
    bool isHistory,
    String suggestion,
  ) {
    ColorScheme colors = Theme.of(context).colorScheme;
    var searchCubit = context.read<SearchCubit>();
    var tvCubit = context.read<TvSearchCubit>();

    return TvButton(
      onPressed: (context) {
        tvCubit.resetResults();
        searchCubit.setSearchQuery(suggestion);
        searchCubit.getSuggestions(hideResult: false);
      },
      focusedColor: colors.secondaryContainer,
      unfocusedColor: Colors.transparent,
      child: isHistory
          ? Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 8.0,
                horizontal: 16,
              ),
              child: Row(
                children: [
                  const Icon(Icons.history),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(suggestion),
                  ),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 8.0,
                horizontal: 16,
              ),
              child: Text(suggestion),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    var locals = AppLocalizations.of(context)!;

    var colors = Theme.of(context).colorScheme;

    var settings = context.read<SettingsCubit>();
    return Scaffold(
      body: TvOverscan(
        child: DefaultTextStyle(
          style: textTheme.bodyLarge!,
          child: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (context) => TvSearchCubit(const TvSearchState()),
              ),
              BlocProvider(
                create: (context) => SearchCubit(
                  SearchState.init(),
                  settings,
                  listenToQueryChanges: false,
                ),
              ),
            ],
            child: Builder(
              builder: (context) {
                var tvCubit = context.read<TvSearchCubit>();
                var searchCubit = context.read<SearchCubit>();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(locals.search, style: textTheme.titleLarge),
                    TvTextField(
                      leading: Icon(Icons.search, color: colors.secondary),
                      controller: searchCubit.state.queryController,
                      autofocus: true,
                      autocorrect: true,
                      focusNode: tvCubit.searchFocus,
                      onSubmitted: (value) {
                        tvCubit.resetResults();
                        searchCubit.search(value);
                        if (value.isNotEmpty) {
                          searchCubit.getSuggestions(hideResult: false);
                        }
                      },
                      textInputAction: TextInputAction.search,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: BlocBuilder<SearchCubit, SearchState>(
                          buildWhen: (prev, curr) =>
                              prev.showResults != curr.showResults ||
                              prev.searchRevision != curr.searchRevision ||
                              prev.submittedQuery != curr.submittedQuery,
                          builder: (context, search) {
                            if (!search.showResults) {
                              return const SizedBox.shrink();
                            }
                            final query = search.submittedQuery;
                            final revision = search.searchRevision;
                            final resultKey = '$query:$revision';

                            return FocusScope(
                              onKeyEvent: tvCubit.handleResultScopeKeyEvent,
                              canRequestFocus: true,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 200,
                                    child:
                                        BlocBuilder<SearchCubit, SearchState>(
                                          buildWhen: (prev, curr) =>
                                              prev.suggestions !=
                                                  curr.suggestions ||
                                              prev.searchHistory !=
                                                  curr.searchHistory ||
                                              prev.submittedQuery !=
                                                  curr.submittedQuery,
                                          builder: (context, suggestionState) {
                                            final showHistory = suggestionState
                                                .submittedQuery
                                                .isEmpty;
                                            final items = showHistory
                                                ? suggestionState.searchHistory
                                                : suggestionState.suggestions;
                                            return ListView.builder(
                                              shrinkWrap: true,
                                              itemCount: items.length,
                                              itemBuilder: (context, index) =>
                                                  buildSuggestion(
                                                    context,
                                                    showHistory,
                                                    items[index],
                                                  ),
                                            );
                                          },
                                        ),
                                  ),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      controller: tvCubit.scrollController,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          BlocSelector<
                                            TvSearchCubit,
                                            TvSearchState,
                                            bool
                                          >(
                                            selector: (tv) => tv.hasVideos,
                                            builder: (context, hasVideos) =>
                                                Visibility(
                                                  visible: hasVideos,
                                                  child: Text(
                                                    locals.videos,
                                                    style: textTheme.titleLarge,
                                                  ),
                                                ),
                                          ),
                                          Focus(
                                            focusNode: tvCubit.resultFocus,
                                            onFocusChange: (focused) {
                                              if (focused) {
                                                tvCubit.scrollController
                                                    .animateTo(
                                                      0,
                                                      duration:
                                                          animationDuration,
                                                      curve: Curves.easeOutQuad,
                                                    );
                                              }
                                            },
                                            child: TvHorizontalVideoList(
                                              key: ValueKey(
                                                'tv-search-videos-$resultKey',
                                              ),
                                              paginatedVideoList:
                                                  PageBasedPaginatedList<Video>(
                                                    getItemsFunc:
                                                        (
                                                          page,
                                                          maxResults,
                                                        ) => service
                                                            .search(
                                                              query,
                                                              page: page,
                                                              type: SearchType
                                                                  .video,
                                                            )
                                                            .then((value) {
                                                              if (page == 1 &&
                                                                  !searchCubit
                                                                      .isClosed &&
                                                                  searchCubit
                                                                          .state
                                                                          .searchRevision ==
                                                                      revision) {
                                                                tvCubit.setHasVideo(
                                                                  value
                                                                      .videos
                                                                      .isNotEmpty,
                                                                );
                                                              }
                                                              return value
                                                                  .videos;
                                                            }),
                                                    maxResults: searchPageSize,
                                                  ),
                                            ),
                                          ),
                                          BlocSelector<
                                            TvSearchCubit,
                                            TvSearchState,
                                            bool
                                          >(
                                            selector: (tv) => tv.hasChannels,
                                            builder: (context, hasChannels) =>
                                                Visibility(
                                                  visible: hasChannels,
                                                  child: Text(
                                                    locals.channels,
                                                    style: textTheme.titleLarge,
                                                  ),
                                                ),
                                          ),
                                          SizedBox(
                                            height: 60,
                                            child: TvHorizontalPaginatedListView<Channel>(
                                              key: ValueKey(
                                                'tv-search-channels-$resultKey',
                                              ),
                                              getPlaceHolder: () =>
                                                  const Padding(
                                                    padding: EdgeInsets.all(
                                                      8.0,
                                                    ),
                                                    child:
                                                        TvChannelPlaceholder(),
                                                  ),
                                              paginatedList: PageBasedPaginatedList<Channel>(
                                                getItemsFunc:
                                                    (
                                                      page,
                                                      maxResults,
                                                    ) => service
                                                        .search(
                                                          query,
                                                          page: page,
                                                          type: SearchType
                                                              .channel,
                                                        )
                                                        .then((value) {
                                                          if (page == 1 &&
                                                              !searchCubit
                                                                  .isClosed &&
                                                              searchCubit
                                                                      .state
                                                                      .searchRevision ==
                                                                  revision) {
                                                            tvCubit
                                                                .setHasChannels(
                                                                  value
                                                                      .channels
                                                                      .isNotEmpty,
                                                                );
                                                          }
                                                          return value.channels;
                                                        }),
                                                maxResults: searchPageSize,
                                              ),
                                              startItems: const [],
                                              itemBuilder: (e) => Padding(
                                                padding: const EdgeInsets.all(
                                                  8.0,
                                                ),
                                                child: TvButton(
                                                  onPressed: (context) =>
                                                      openChannel(context, e),
                                                  borderRadius: 20,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          8.0,
                                                        ),
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(e.author),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          BlocSelector<
                                            TvSearchCubit,
                                            TvSearchState,
                                            bool
                                          >(
                                            selector: (tv) => tv.hasPlaylists,
                                            builder: (context, hasPlaylists) =>
                                                Visibility(
                                                  visible: hasPlaylists,
                                                  child: Text(
                                                    locals.playlists,
                                                    style: textTheme.titleLarge,
                                                  ),
                                                ),
                                          ),
                                          TvHorizontalItemList<Playlist>(
                                            key: ValueKey(
                                              'tv-search-playlists-$resultKey',
                                            ),
                                            getPlaceholder: () =>
                                                const TvPlaylistPlaceHolder(),
                                            paginatedList:
                                                PageBasedPaginatedList<
                                                  Playlist
                                                >(
                                                  getItemsFunc:
                                                      (
                                                        page,
                                                        maxResults,
                                                      ) => service
                                                          .search(
                                                            query,
                                                            page: page,
                                                            type: SearchType
                                                                .playlist,
                                                          )
                                                          .then((value) {
                                                            if (page == 1 &&
                                                                !searchCubit
                                                                    .isClosed &&
                                                                searchCubit
                                                                        .state
                                                                        .searchRevision ==
                                                                    revision) {
                                                              tvCubit.setHasPlaylists(
                                                                value
                                                                    .playlists
                                                                    .isNotEmpty,
                                                              );
                                                            }
                                                            return value
                                                                .playlists;
                                                          }),
                                                  maxResults: searchPageSize,
                                                ),
                                            buildItem: (context, index, item) =>
                                                Padding(
                                                  padding: const EdgeInsets.all(
                                                    8.0,
                                                  ),
                                                  child: PlaylistInList(
                                                    playlist: item,
                                                    canDeleteVideos: false,
                                                    isTv: true,
                                                    // cameFromSearch: true,
                                                  ),
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  openChannel(BuildContext context, Channel c) {
    AutoRouter.of(context).push(TvChannelRoute(channelId: c.authorId));
  }
}
