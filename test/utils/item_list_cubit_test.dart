import 'dart:async';

import 'package:flickloft/settings/models/errors/invidious_service_error.dart';
import 'package:flickloft/utils/models/paginated_list.dart';
import 'package:flickloft/utils/states/item_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingList extends PaginatedList<String> {
  final Object error;

  _FailingList(this.error);

  @override
  Future<List<String>> getItems() async => throw error;

  @override
  Future<List<String>> getMoreItems() async => throw error;

  @override
  Future<List<String>> refresh() async => throw error;

  @override
  bool getHasMore() => false;

  @override
  bool hasRefresh() => true;
}

Future<ItemListCubit<String>> _mountList(
  WidgetTester tester,
  PaginatedList<String> items,
) async {
  late ItemListCubit<String> cubit;
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider(
        create: (context) =>
            cubit = ItemListCubit(ItemListState(itemList: items)),
        child: BlocBuilder<ItemListCubit<String>, ItemListState<String>>(
          builder: (context, state) => state.error != ItemListErrors.none
              ? TextButton(
                  onPressed: cubit.getItems,
                  child: const Text('Retry'),
                )
              : ListView.builder(
                  controller: cubit.scrollController,
                  itemExtent: 250,
                  itemCount: state.items.length,
                  itemBuilder: (context, index) => Text(state.items[index]),
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}

void main() {
  testWidgets('fills a tall viewport when retry reattaches the list', (
    tester,
  ) async {
    final pages = <int>[];
    var failFirstRequest = true;
    final cubit = await _mountList(
      tester,
      PageBasedPaginatedList(
        maxResults: 1,
        getItemsFunc: (page, _) async {
          if (failFirstRequest) {
            failFirstRequest = false;
            throw InvidiousServiceError('Server down');
          }
          pages.add(page);
          return ['$page'];
        },
      ),
    );

    expect(cubit.scrollController.hasClients, isFalse);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(pages, [1, 2, 3]);
    expect(cubit.scrollController.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('stops filling the viewport when the list ends', (tester) async {
    final pages = <int>[];
    final cubit = await _mountList(
      tester,
      PageBasedPaginatedList(
        maxResults: 1,
        getItemsFunc: (page, _) async {
          pages.add(page);
          return page == 1 ? ['video'] : [];
        },
      ),
    );

    expect(pages, [1, 2]);
    expect(cubit.state.items, ['video']);
  });

  test('InvidiousServiceError.toString includes its message', () {
    final err = InvidiousServiceError('Invalid scope');
    expect(err.toString(), 'InvidiousServiceError: Invalid scope');
  });

  test(
    'ItemListCubit handles InvidiousServiceError without uncaught throw',
    () async {
      Object? uncaught;
      await runZonedGuarded(() async {
        final cubit = ItemListCubit<String>(
          ItemListState(
            itemList: _FailingList(InvidiousServiceError('Invalid scope')),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.loading, isFalse);
        expect(cubit.state.error, ItemListErrors.invalidScope);
        expect(cubit.state.items, isEmpty);
        await cubit.close();
      }, (error, _) => uncaught = error);

      expect(uncaught, isNull);
    },
  );

  test(
    'ItemListCubit maps generic InvidiousServiceError to couldNotFetchItems',
    () async {
      Object? uncaught;
      await runZonedGuarded(() async {
        final cubit = ItemListCubit<String>(
          ItemListState(
            itemList: _FailingList(InvidiousServiceError('Server down')),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.loading, isFalse);
        expect(cubit.state.error, ItemListErrors.couldNotFetchItems);
        await cubit.close();
      }, (error, _) => uncaught = error);

      expect(uncaught, isNull);
    },
  );
}
