import 'package:flickloft/app/views/components/keyboard_shortcut_help.dart';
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
  static bool _isEditable(FocusNode node) =>
      node.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  static bool _targetsEditable(FocusNode node) {
    if (node is! FocusScopeNode) return _isEditable(node);
    final child = node.focusedChild;
    if (child != null) return _targetsEditable(child);
    final controls = node.traversalDescendants.where(
      (descendant) => descendant is! FocusScopeNode,
    );
    return controls.isNotEmpty && controls.every(_isEditable);
  }

  late final _vimTraversal = ReadingOrderTraversalPolicy(
    requestFocusCallback:
        (node, {alignmentPolicy, alignment, duration, curve}) {
          if (_targetsEditable(node)) return;
          FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
            VideoListItem.primaryFocusTarget(node),
            alignmentPolicy: alignmentPolicy,
            alignment: alignment,
            duration: duration,
            curve: curve,
          );
        },
  );

  bool _moveFocus(FocusNode focused, TraversalDirection direction) {
    final nearestScope = focused.nearestScope;
    if (nearestScope == null) return false;
    var scope = nearestScope;
    while (scope.directionalTraversalEdgeBehavior ==
        TraversalEdgeBehavior.parentScope) {
      final parent = scope.enclosingScope;
      if (parent == null || parent == FocusManager.instance.rootScope) break;
      scope = parent;
    }
    // Skip text fields for Vim motions without changing normal Tab traversal.
    final editables = scope.traversalDescendants
        .where(_targetsEditable)
        .toList();
    for (final node in editables) {
      node.skipTraversal = true;
    }
    try {
      return _vimTraversal.inDirection(focused, direction);
    } finally {
      for (final node in editables) {
        node.skipTraversal = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!supportsKeyboardShortcuts) return widget.child;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: (_, event) {
        final focused = FocusManager.instance.primaryFocus;
        final focusedContext = focused?.context;
        if (focused == null || focusedContext == null || _isEditable(focused)) {
          return KeyEventResult.ignored;
        }

        final keyboard = HardwareKeyboard.instance;
        if (keyboardHelpShortcut.accepts(event, keyboard) &&
            Navigator.maybeOf(focusedContext) != null) {
          showKeyboardShortcutHelp(focusedContext);
          return KeyEventResult.handled;
        }

        final inPopup = ModalRoute.of(focusedContext) is PopupRoute;
        if (!inPopup && context.read<PlayerCubit>().state.isExpanded) {
          return KeyEventResult.ignored;
        }
        if (!inPopup &&
            const CharacterActivator(
              '/',
              includeRepeats: false,
            ).accepts(event, keyboard)) {
          widget.onSearch();
          return KeyEventResult.handled;
        }

        final key = event.logicalKey;
        if ((key == LogicalKeyboardKey.escape ||
                key == LogicalKeyboardKey.backspace) &&
            SingleActivator(
              key,
              includeRepeats: false,
            ).accepts(event, keyboard)) {
          final router = Router.maybeOf(focusedContext);
          if (router != null) {
            router.routerDelegate.popRoute();
          } else {
            Navigator.maybeOf(focusedContext)?.maybePop();
          }
          return KeyEventResult.handled;
        }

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

        return _moveFocus(focused, direction)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: widget.child,
    );
  }
}
