import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:logging/logging.dart';

part 'thumbnail.freezed.dart';

final _log = Logger('ThumbnailCubit');

class ThumbnailCubit extends Cubit<ThumbnailState> {
  final List<String> _initialUrls;
  final Duration retryDelay;
  final int maxRetries;
  Timer? _retryTimer;
  int _retryCount = 0;

  ThumbnailCubit(
    super.initialState, {
    this.retryDelay = const Duration(seconds: 2),
    this.maxRetries = 3,
  }) : _initialUrls = List.unmodifiable(initialState.urls) {
    init();
  }

  init() {
    if (state.urls.isNotEmpty) {
      emit(state.copyWith(selected: state.urls.first));
    }
  }

  onThumbnailFailed() {
    if (isClosed) return;
    _log.fine('Failed to load thumbnail ${state.selected}, trying another one');
    if (state.urls.length > 1) {
      final remaining = state.urls.sublist(1);
      emit(state.copyWith(urls: remaining, selected: remaining.first));
      return;
    }

    emit(state.copyWith(urls: const [], selected: null));
    if (_initialUrls.isNotEmpty && _retryCount < maxRetries) {
      _retryTimer?.cancel();
      _retryTimer = Timer(retryDelay * (1 << _retryCount), () {
        if (isClosed) return;
        _retryCount++;
        emit(state.copyWith(urls: _initialUrls, selected: _initialUrls.first));
      });
    }
  }

  @override
  Future<void> close() {
    _retryTimer?.cancel();
    return super.close();
  }
}

@freezed
sealed class ThumbnailState with _$ThumbnailState {
  const factory ThumbnailState({
    @Default([]) List<String> urls,
    String? selected,
  }) = _ThumbnailState;
}
