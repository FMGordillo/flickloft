import 'dart:async';

import 'package:flickloft/videos/models/video.dart';
import 'package:flutter/material.dart';
import 'package:flickloft/channels/models/channel_videos.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/videos/views/components/video_list.dart';

import '../../../utils/models/paginated_list.dart';
import '../../models/channel.dart';

class ChannelVideosView extends StatelessWidget {
  final Channel channel;
  final Future<VideosWithContinuation> Function(
    String channelId,
    String? continuation,
  )
  getVideos;

  const ChannelVideosView({
    super.key,
    required this.channel,
    required this.getVideos,
  });

  @override
  Widget build(BuildContext context) {
    var colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: innerHorizontalPadding),
      child: Container(
        color: colorScheme.surface,
        child: VideoList(
          paginatedVideoList: ContinuationList<Video>(
            (continuation) => getVideos(channel.authorId, continuation),
          ),
          // tags: 'channel-video-list-${(key as ValueKey<String>).value}'
        ),
      ),
    );
  }
}
