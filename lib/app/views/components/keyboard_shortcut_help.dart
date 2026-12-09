import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const keyboardHelpShortcut = CharacterActivator('?', includeRepeats: false);

void showKeyboardShortcutHelp(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) {
      final locals = AppLocalizations.of(context)!;
      final sectionStyle = Theme.of(context).textTheme.titleSmall;
      void close() => Navigator.of(context).pop();

      return CallbackShortcuts(
        bindings: {
          keyboardHelpShortcut: close,
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): close,
        },
        child: AlertDialog(
          title: Text(locals.keyboardShortcuts),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(locals.browsing, style: sectionStyle),
              Text(locals.browsingShortcutGuide),
              const SizedBox(height: 16),
              Text(locals.search, style: sectionStyle),
              Text(locals.searchShortcutGuide),
              const SizedBox(height: 16),
              Text(locals.videoPlayer, style: sectionStyle),
              Text(locals.playerShortcutGuide),
            ],
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: close,
              child: Text(MaterialLocalizations.of(context).closeButtonTooltip),
            ),
          ],
        ),
      );
    },
  );
}
