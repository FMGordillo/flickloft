import 'package:bloc/bloc.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/search/models/db/search_history_item.dart';
import 'package:flickloft/search/models/search_sort_by.dart';
import 'package:flickloft/search/states/search_filter.dart';

import '../../channels/models/channel.dart';
import '../../playlists/models/playlist.dart';
import '../../settings/states/settings.dart';

part 'search.freezed.dart';

class SearchCubit<T extends SearchState> extends Cubit<SearchState> {
  final SettingsCubit settings;
  late String _observedQuery;
  String? _submittedQuery;
  int _suggestionRequest = 0;

  SearchCubit(super.initialState, this.settings) {
    onInit();
  }

  void onInit() {
    _observedQuery = state.queryController.text;
    state.queryController.addListener(_queryChanged);
    getHistory();
    if (state.searchNow) {
      search(state.queryController.value.text);
    }
  }

  void _queryChanged() {
    final query = state.queryController.text;
    if (query == _observedQuery) return;
    _observedQuery = query;
    getSuggestions();
  }

  @override
  Future<void> close() async {
    EasyDebounce.cancel('search-suggestions');
    state.queryController.dispose();
    super.close();
  }

  void onFiltersChanged(SearchFiltersState newValue) {
    emit(state.copyWith(filters: newValue));
  }

  void sortChanged(SearchSortBy? value) {
    emit(state.copyWith(sortBy: value ?? state.sortBy));
    search(state.queryController.value.text);
  }

  // returns true search is already cleared
  bool searchCleared() {
    if (state.queryController.value.text.isEmpty) {
      return true;
    } else {
      _submittedQuery = null;
      state.queryController.clear();
      emit(state.copyWith(showResults: false));
      return false;
    }
  }

  void discardDraft() {
    EasyDebounce.cancel('search-suggestions');
    _suggestionRequest++;
    _observedQuery = _submittedQuery ?? '';
    if (state.queryController.text != _observedQuery) {
      state.queryController.value = TextEditingValue(
        text: _observedQuery,
        selection: TextSelection.collapsed(offset: _observedQuery.length),
      );
    }
    emit(state.copyWith(showResults: _submittedQuery != null, suggestions: []));
  }

  clearSearch() {
    emit(state.copyWith(showResults: false));
  }

  void getSuggestions({bool hideResult = true}) {
    final request = ++_suggestionRequest;
    emit(state.copyWith(showResults: !hideResult));
    if (!settings.state.distractionFreeMode) {
      EasyDebounce.debounce(
        'search-suggestions',
        const Duration(milliseconds: 500),
        () async {
          if (isClosed) return;
          try {
            var suggestions = (await service.getSearchSuggestion(
              state.queryController.value.text,
            )).suggestions;
            if (!isClosed && request == _suggestionRequest) {
              emit(state.copyWith(suggestions: suggestions));
            }
          } catch (_) {
            // Suggestions are best-effort; ignore transient server errors.
          }
        },
      );
    }
  }

  getHistory() {
    emit(
      state.copyWith(
        searchHistory: settings.state.useSearchHistory
            ? db.getSearchHistory()
            : [],
      ),
    );
  }

  search(String value) async {
    final query = state.queryController.text;
    _submittedQuery = query;
    emit(state.copyWith(showResults: true));
    if (query.isNotEmpty && settings.state.useSearchHistory) {
      await db.addToSearchHistory(
        SearchHistoryItem(
          query,
          (DateTime.now().millisecondsSinceEpoch / 1000).round(),
        ),
      );
    }
    getHistory();
  }

  setSearchQuery(String e) {
    state.queryController.text = e;
    search(e);
  }

  removeFromHistory(String e) async {
    await db.deleteFromSearchHistory(e);
    getHistory();
  }
}

@freezed
sealed class SearchState with _$SearchState {
  const factory SearchState({
    required TextEditingController queryController,
    @Default(false) bool searchNow,
    @Default([]) List<String> suggestions,
    @Default(SearchSortBy.relevance) SearchSortBy sortBy,
    @Default(false) bool showResults,
    @Default(1) int videoPage,
    @Default(1) int channelPage,
    @Default(1) int playlistPage,
    @Default([]) List<String> searchHistory,
    @Default(SearchFiltersState()) SearchFiltersState filters,
  }) = _SearchState;

  static SearchState init({
    TextEditingController? queryController,
    int? selectedIndex,
    List<Video>? videos,
    List<Channel>? channels,
    List<Playlist>? playlists,
    bool? useHistory,
    bool? searchNow,
    List<String>? suggestions,
    SearchSortBy? sortBy,
    bool? showResults,
    bool? loading,
    int? videoPage,
    channelPage,
    playlistPage,
    String? query,
  }) {
    return SearchState(
      queryController:
          queryController ?? TextEditingController(text: query ?? ''),
      searchNow: searchNow ?? false,
      suggestions: suggestions ?? [],
      sortBy: sortBy ?? SearchSortBy.relevance,
      showResults: showResults ?? false,
      videoPage: videoPage ?? 1,
      channelPage: channelPage ?? 1,
      playlistPage: playlistPage ?? 1,
    );
  }
}
