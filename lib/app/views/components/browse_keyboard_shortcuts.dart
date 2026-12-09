import 'package:flickloft/globals.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/videos/views/components/video_in_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BrowseKeyboardShortcuts extends StatefulWidget {
  const BrowseKeyboardShortcuts({
    super.key,
    required this.onSearch,
    required this.child,
  });

  final VoidCallback onSearch;
  final Widget child;

  @override
  State<BrowseKeyboardShortcuts> createState() =>
      _BrowseKeyboardShortcutsState();
}

class _BrowseKeyboardShortcutsState extends State<BrowseKeyboardShortcuts> {
  late final _vimTraversal = ReadingOrderTraversalPolicy(
    requestFocusCallback:
        (node, {alignmentPolicy, alignment, duration, curve}) {
          FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
            VideoListItem.primaryFocusTarget(node),
            alignmentPolicy: alignmentPolicy,
            alignment: alignment,
            duration: duration,
            curve: curve,
          );
        },
  );

  @override
  Widget build(BuildContext context) {
    if (!supportsKeyboardShortcuts) return widget.child;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: (_, event) {
        final focused = FocusManager.instance.primaryFocus;
        if (focused?.context?.findAncestorWidgetOfExactType<EditableText>() !=
                null ||
            context.read<PlayerCubit>().state.isExpanded) {
          return KeyEventResult.ignored;
        }

        final keyboard = HardwareKeyboard.instance;
        if (const CharacterActivator(
          '/',
          includeRepeats: false,
        ).accepts(event, keyboard)) {
          widget.onSearch();
          return KeyEventResult.handled;
        }

        final key = event.logicalKey;
        final direction = switch (key) {
          LogicalKeyboardKey.keyH => TraversalDirection.left,
          LogicalKeyboardKey.keyJ => TraversalDirection.down,
          LogicalKeyboardKey.keyK => TraversalDirection.up,
          LogicalKeyboardKey.keyL => TraversalDirection.right,
          _ => null,
        };
        if (direction == null ||
            !SingleActivator(key).accepts(event, keyboard)) {
          return KeyEventResult.ignored;
        }

        return _vimTraversal.inDirection(focused!, direction)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: widget.child,
    );
  }
}
