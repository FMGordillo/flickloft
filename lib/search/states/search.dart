import 'package:bloc/bloc.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/search/models/db/search_history_item.dart';
import 'package:flickloft/search/models/search_sort_by.dart';
import 'package:flickloft/search/states/search_filter.dart';
import 'package:logging/logging.dart';

import '../../channels/models/channel.dart';
import '../../playlists/models/playlist.dart';
import '../../settings/states/settings.dart';

part 'search.freezed.dart';

final _log = Logger('SearchCubit');

class SearchCubit<T extends SearchState> extends Cubit<SearchState> {
  final SettingsCubit settings;
  final bool listenToQueryChanges;
  late String _observedQuery;
  String? _submittedQuery;
  int _suggestionRequest = 0;
  late final String _suggestionsDebounceTag = 'search-suggestions-$hashCode';

  SearchCubit(
    super.initialState,
    this.settings, {
    this.listenToQueryChanges = true,
  }) {
    onInit();
  }

  void onInit() {
    _observedQuery = state.queryController.text;
    if (listenToQueryChanges) {
      state.queryController.addListener(_queryChanged);
    }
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
    EasyDebounce.cancel(_suggestionsDebounceTag);
    if (listenToQueryChanges) {
      state.queryController.removeListener(_queryChanged);
    }
    state.queryController.dispose();
    return super.close();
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
      EasyDebounce.cancel(_suggestionsDebounceTag);
      _submittedQuery = null;
      _observedQuery = '';
      state.queryController.clear();
      emit(state.copyWith(showResults: false, suggestions: const []));
      return false;
    }
  }

  void discardDraft() {
    EasyDebounce.cancel(_suggestionsDebounceTag);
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
    if (hideResult && state.showResults) {
      emit(state.copyWith(showResults: false));
    }
    final query = state.queryController.text;
    if (query.isEmpty) {
      EasyDebounce.cancel(_suggestionsDebounceTag);
      if (state.suggestions.isNotEmpty) {
        emit(state.copyWith(suggestions: const []));
      }
      return;
    }
    if (!settings.state.distractionFreeMode) {
      EasyDebounce.debounce(
        _suggestionsDebounceTag,
        const Duration(milliseconds: 500),
        () async {
          if (isClosed) return;
          try {
            var suggestions = (await service.getSearchSuggestion(
              query,
            )).suggestions;
            if (!isClosed &&
                request == _suggestionRequest &&
                state.queryController.text == query) {
              emit(state.copyWith(suggestions: suggestions));
            }
          } catch (err, stackTrace) {
            // Suggestions are best-effort; ignore transient server errors.
            _log.warning('Could not fetch search suggestions', err, stackTrace);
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
    final query = value.isNotEmpty ? value : state.queryController.text;
    _observedQuery = query;
    if (state.queryController.text != query) {
      state.queryController.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
    }
    if (query.isEmpty) {
      _submittedQuery = null;
      clearSearch();
      return;
    }
    _submittedQuery = query;
    emit(
      state.copyWith(
        showResults: true,
        submittedQuery: query,
        searchRevision: state.searchRevision + 1,
      ),
    );
    if (settings.state.useSearchHistory) {
      await db.addToSearchHistory(
        SearchHistoryItem(
          query,
          (DateTime.now().millisecondsSinceEpoch / 1000).round(),
        ),
      );
    }
    if (!isClosed) {
      getHistory();
    }
  }

  setSearchQuery(String e) {
    EasyDebounce.cancel(_suggestionsDebounceTag);
    _observedQuery = e;
    state.queryController.value = TextEditingValue(
      text: e,
      selection: TextSelection.collapsed(offset: e.length),
    );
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
    @Default('') String submittedQuery,
    @Default(0) int searchRevision,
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
