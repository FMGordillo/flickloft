import 'package:auto_route/annotations.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/search/models/search_type.dart';
import 'package:flickloft/search/states/search.dart';
import 'package:flickloft/search/views/screens/search.dart';
import 'package:flickloft/utils/models/paginated_list.dart';
import 'package:flickloft/videos/views/components/video_list.dart';

@RoutePage()
class SearchVideoTab extends StatelessWidget {
  const SearchVideoTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final query = context.select(
          (SearchCubit s) => s.state.queryController.value.text,
        );
        final sortBy = context.select(
          (SearchCubit s) => s.state.filters.sortBy,
        );
        final date = context.select((SearchCubit s) => s.state.filters.date);
        final duration = context.select(
          (SearchCubit s) => s.state.filters.duration,
        );

        return VideoList(
          key: UniqueKey(),
          paginatedVideoList: PageBasedPaginatedList<Video>(
            getItemsFunc: (page, maxResults) => service
                .search(
                  query,
                  page: page,
                  sortBy: sortBy,
                  type: SearchType.video,
                  date: date,
                  duration: duration,
                )
                .then((value) => value.videos),
            maxResults: searchPageSize,
          ),
        );
      },
    );
  }
}
