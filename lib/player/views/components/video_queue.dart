import 'package:flickloft/videos/models/ided_video.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_swipe_action_cell/core/cell.dart';
import 'package:flickloft/downloads/models/downloaded_video.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/player/states/video_queue.dart';
import 'package:flickloft/videos/views/components/compact_video.dart';

import '../../../globals.dart';

class VideoQueue extends StatelessWidget {
  const VideoQueue({super.key});

  List<Widget> _keyboardActions(
    BuildContext context,
    int index,
    int length,
    String videoId,
    bool isPlaying,
  ) {
    if (!supportsKeyboardShortcuts) return const [];
    final player = context.read<PlayerCubit>();
    final locals = WidgetsLocalizations.of(context);
    return [
      IconButton(
        tooltip: locals.reorderItemUp,
        onPressed: index > 0
            ? () => player.onQueueReorder(index, index - 1)
            : null,
        icon: const Icon(Icons.arrow_upward),
      ),
      IconButton(
        tooltip: locals.reorderItemDown,
        onPressed: index + 1 < length
            ? () => player.onQueueReorder(index, index + 1)
            : null,
        icon: const Icon(Icons.arrow_downward),
      ),
      if (!isPlaying)
        IconButton(
          tooltip: AppLocalizations.of(context)!.delete,
          onPressed: () => player.removeVideoFromQueue(videoId),
          icon: const Icon(Icons.clear),
        ),
    ];
  }

  Widget onlineVideoQueue(BuildContext context, int index, Video video) {
    var controller = context.read<PlayerCubit>();
    var state = controller.state;
    bool isPlaying = video.videoId == state.currentlyPlaying?.videoId;
    return SwipeActionCell(
      key: ValueKey('$index-${video.videoId}'),
      trailingActions: isPlaying
          ? []
          : [
              SwipeAction(
                performsFirstActionWithFullSwipe: true,
                onTap: (handler) async {
                  await handler(true);
                  return controller.removeVideoFromQueue(video.videoId);
                },
                color: Colors.red.shade400,
                icon: const Icon(Icons.clear, color: Colors.white),
              ),
            ],
      child: CompactVideo(
        onTap: isPlaying ? () {} : () => controller.skipToVideo(index),
        video: video,
        highlighted: isPlaying,
        trailing: _keyboardActions(
          context,
          index,
          state.videos.length,
          video.videoId,
          isPlaying,
        ),
      ),
    );
  }

  Widget offlineVideoQueue(BuildContext context, int index, DownloadedVideo v) {
    var colors = Theme.of(context).colorScheme;
    var controller = context.read<PlayerCubit>();
    var state = controller.state;
    bool isPlaying = state.offlineCurrentlyPlaying?.videoId == v.videoId;

    return SwipeActionCell(
      key: ValueKey('$index-${v.videoId}'),
      trailingActions: isPlaying
          ? []
          : [
              SwipeAction(
                performsFirstActionWithFullSwipe: true,
                onTap: (handler) async {
                  await handler(true);
                  return controller.removeVideoFromQueue(v.videoId);
                },
                color: Colors.red.shade400,
                icon: const Icon(Icons.clear, color: Colors.white),
              ),
            ],
      child: CompactVideo(
        onTap: isPlaying ? () {} : () => controller.skipToVideo(index),
        offlineVideo: v,
        highlighted: isPlaying,
        trailing: [
          ..._keyboardActions(
            context,
            index,
            state.offlineVideos.length,
            v.videoId,
            isPlaying,
          ),
          v.audioOnly
              ? Icon(Icons.audiotrack, color: colors.secondary)
              : const SizedBox.shrink(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var controller = context.read<PlayerCubit>();
    var state = controller.state;
    return state.videos.isNotEmpty || state.offlineVideos.isNotEmpty
        ? BlocProvider(
            create: (BuildContext context) =>
                VideoQueueCubit(ScrollController()),
            child: BlocBuilder<VideoQueueCubit, ScrollController>(
              builder: (context, scrollController) {
                return BlocConsumer<PlayerCubit, PlayerState>(
                  listenWhen: (previous, current) =>
                      (previous.currentlyPlaying?.videoId ??
                          previous.offlineCurrentlyPlaying?.videoId) !=
                      (current.currentlyPlaying?.videoId ??
                          current.offlineCurrentlyPlaying?.videoId),
                  listener: (context, state) {
                    List<IdedVideo> videos = (state.videos.isNotEmpty
                        ? state.videos
                        : state.offlineVideos);

                    final offset =
                        ((videos.indexWhere(
                              (element) =>
                                  element.videoId ==
                                  (state.currentlyPlaying?.videoId ??
                                      state.offlineCurrentlyPlaying?.videoId),
                            )) -
                            1) *
                        (compactVideoHeight + innerHorizontalPadding);
                    bool goingDown = offset > scrollController.offset;

                    // if we want to go up and we're already at the top we don't do anything
                    if ((!goingDown && scrollController.offset == 0)
                        // if we want to go down and we're already at the bottom we don't do anything
                        ||
                        (goingDown &&
                            scrollController.offset ==
                                scrollController.position.maxScrollExtent)) {
                      return;
                    }
                    scrollController.animateTo(
                      offset,
                      duration: animationDuration * 4,
                      curve: Curves.easeInOutQuad,
                    );
                  },
                  buildWhen: (previous, current) =>
                      previous.videos != current.videos ||
                      previous.videos.length != current.videos.length ||
                      previous.offlineVideos != current.offlineVideos ||
                      previous.offlineVideos.length !=
                          current.offlineVideos.length ||
                      // previous.currentIndex != current.currentIndex ||
                      previous.currentlyPlaying != current.currentlyPlaying ||
                      previous.offlineCurrentlyPlaying !=
                          current.offlineCurrentlyPlaying,
                  builder: (context, state) => ReorderableListView.builder(
                    scrollController: scrollController,
                    itemCount: state.videos.isNotEmpty
                        ? state.videos.length
                        : state.offlineVideos.length,
                    onReorder: controller.onQueueReorder,
                    itemBuilder: (context, index) => state.videos.isNotEmpty
                        ? onlineVideoQueue(context, index, state.videos[index])
                        : offlineVideoQueue(
                            context,
                            index,
                            state.offlineVideos[index],
                          ),
                  ),
                );
              },
            ),
          )
        : const Text('empty queue, should never be displayed');
  }
}
