import 'package:bloc/bloc.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:flickloft/utils/models/paginated_list.dart';
import 'package:logging/logging.dart';

part 'paginated_list_view.freezed.dart';

final _log = Logger('PaginatedListCubit');

class PaginatedListCubit<T> extends Cubit<PaginatedListViewController<T>> {
  final ScrollController scrollController = ScrollController();
  late final String _debounceTag = 'get-more-items-$hashCode';

  PaginatedListCubit(super.initialState) {
    onInit();
  }

  void onInit() {
    scrollController.addListener(getMore);
    getItems();
  }

  @override
  close() async {
    EasyDebounce.cancel(_debounceTag);
    scrollController.dispose();
    return super.close();
  }

  getItems() async {
    emit(state.copyWith(loading: true));
    try {
      var items = await state.paginatedList.getItems();
      if (!isClosed) {
        emit(state.copyWith(loading: false, items: items));
      }
    } catch (err, stackTrace) {
      _log.warning('Could not fetch paginated items', err, stackTrace);
      if (!isClosed) {
        emit(state.copyWith(loading: false));
      }
    }
  }

  getMore() {
    if (state.paginatedList.getHasMore()) {
      if (scrollController.hasClients) {
        if (scrollController.position.maxScrollExtent * 0.9 <
            scrollController.offset) {
          EasyDebounce.debounce(
            _debounceTag,
            const Duration(milliseconds: 250),
            () async {
              if (isClosed) return;
              emit(state.copyWith(loading: true));
              try {
                List<T> i = await state.paginatedList.getMoreItems();
                if (!isClosed) {
                  var items = List<T>.from(state.items)..addAll(i);
                  emit(state.copyWith(items: items, loading: false));
                }
              } catch (err, stackTrace) {
                _log.warning(
                  'Could not fetch more paginated items',
                  err,
                  stackTrace,
                );
                if (!isClosed) {
                  emit(state.copyWith(loading: false));
                }
              }
            },
          );
        }
      }
    }
  }
}

@freezed
sealed class PaginatedListViewController<T>
    with _$PaginatedListViewController<T> {
  const factory PaginatedListViewController({
    required PaginatedList<T> paginatedList,
    @Default([]) List<T> items,
    @Default(false) bool loading,
  }) = _PaginatedListViewController<T>;

  static PaginatedListViewController<V> init<V>({
    required PaginatedList<V> paginatedList,
    List<V>? startItems,
  }) {
    return PaginatedListViewController<V>(
      paginatedList: paginatedList,
      items: startItems ?? [],
    );
  }
}
