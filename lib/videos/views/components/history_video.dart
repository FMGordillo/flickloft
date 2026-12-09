import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/videos/views/components/compact_video.dart';

import '../../../utils/views/components/placeholders.dart';
import '../../states/history.dart';

class HistoryVideoView extends StatelessWidget {
  final String videoId;
  final VoidCallback? onRemove;

  const HistoryVideoView({super.key, required this.videoId, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HistoryItemCubit(HistoryItemState(videoId: videoId)),
      child: BlocBuilder<HistoryItemCubit, HistoryItemState>(
        builder: (context, state) {
          return AnimatedCrossFade(
            firstChild: const CompactVideoPlaceHolder(),
            secondChild: state.cachedVid != null
                ? CompactVideo(
                    onTap: () => AutoRouter.of(
                      context,
                    ).push(VideoRoute(videoId: state.cachedVid!.videoId)),
                    video: state.cachedVid?.toVideo(),
                    trailing: [
                      if (onRemove != null)
                        IconButton(
                          tooltip: AppLocalizations.of(context)!.delete,
                          onPressed: onRemove,
                          icon: const Icon(Icons.delete),
                        ),
                    ],
                  )
                : const CompactVideoPlaceHolder(),
            crossFadeState: state.loading
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: animationDuration,
          );
        },
      ),
    );
  }
}
