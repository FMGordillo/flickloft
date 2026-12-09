import 'package:flickloft/player/states/interfaces/media_player.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PlayerKeyboardShortcuts extends StatefulWidget {
  const PlayerKeyboardShortcuts({super.key, required this.child});

  final Widget child;

  @override
  State<PlayerKeyboardShortcuts> createState() =>
      _PlayerKeyboardShortcutsState();
}

class _PlayerKeyboardShortcutsState extends State<PlayerKeyboardShortcuts> {
  late final _focus = FocusScopeNode(
    skipTraversal: true,
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
    onKeyEvent: _handleKey,
  );

  bool get _supported =>
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.linux ||
        TargetPlatform.macOS ||
        TargetPlatform.windows => true,
        _ => false,
      };

  bool _active(PlayerState state) =>
      state.hasVideo &&
      !state.isMini &&
      !state.isHidden &&
      !state.isClosing &&
      !state.isPip;

  @override
  void initState() {
    super.initState();
    if (_supported) _updateFocus(context.read<PlayerCubit>().state);
  }

  void _updateFocus(PlayerState state) {
    if (_active(state)) {
      _focus.requestFocus();
    } else {
      _focus.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final player = context.read<PlayerCubit>();
    final keyboard = HardwareKeyboard.instance;
    if (!_active(player.state) ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final isSeek = switch (key) {
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.keyJ ||
      LogicalKeyboardKey.keyL => true,
      _ => false,
    };
    if (event is! KeyDownEvent && !(event is KeyRepeatEvent && isSeek)) {
      return KeyEventResult.ignored;
    }

    final fullScreen =
        player.state.fullScreenState == FullScreenState.fullScreen;
    switch (key) {
      case LogicalKeyboardKey.escape:
        if (fullScreen) {
          player.setFullScreen(FullScreenState.notFullScreen);
        } else {
          player.hide();
        }
      case LogicalKeyboardKey.space when node.hasPrimaryFocus:
      case LogicalKeyboardKey.keyK:
        player.togglePlaying();
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.keyJ:
        player.rewind();
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.keyL:
        player.fastForward();
      case LogicalKeyboardKey.keyF:
        player.setFullScreen(
          fullScreen
              ? FullScreenState.notFullScreen
              : FullScreenState.fullScreen,
        );
      case LogicalKeyboardKey.keyM:
        player.setMuted(!player.state.muted);
      case LogicalKeyboardKey.keyC:
        player.toggleSubtitles();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) return widget.child;

    return BlocListener<PlayerCubit, PlayerState>(
      listenWhen: (previous, current) => _active(previous) != _active(current),
      listener: (context, state) => _updateFocus(state),
      child: FocusScope.withExternalFocusNode(
        focusScopeNode: _focus,
        includeSemantics: false,
        child: widget.child,
      ),
    );
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }
}
