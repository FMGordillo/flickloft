import 'dart:async';

import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lan_cast.dart';

bool get supportsLanCast =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<Uri?> pickCastReceiver(BuildContext context) {
  late final discovery = discoverCastReceivers();
  final locals = AppLocalizations.of(context)!;
  return showDialog<Uri>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(locals.castToTv),
      content: FutureBuilder<List<Uri>>(
        future: discovery,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Text(locals.castFailed);
          if (!snapshot.hasData) {
            return const Center(
              heightFactor: 2,
              child: CircularProgressIndicator(),
            );
          }
          final devices = snapshot.data!;
          if (devices.isEmpty) return Text(locals.castNoReceivers);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final device in devices)
                ListTile(
                  leading: const Icon(Icons.tv),
                  title: Text(device.host),
                  onTap: () => Navigator.of(context).pop(device),
                ),
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(locals.cancel),
        ),
      ],
      scrollable: true,
    ),
  );
}

class ReceiveCastDialog extends StatefulWidget {
  const ReceiveCastDialog({super.key});

  @override
  State<ReceiveCastDialog> createState() => _ReceiveCastDialogState();
}

class _ReceiveCastDialogState extends State<ReceiveCastDialog> {
  CastReceiver? _receiver;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final receiver = await CastReceiver.start((command) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        _stop();
        Navigator.of(context).pop(command);
      });
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        await receiver.close();
      } else {
        setState(() => _receiver = receiver);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _stop() {
    final receiver = _receiver;
    _receiver = null;
    if (receiver != null) unawaited(receiver.close());
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locals = AppLocalizations.of(context)!;
    void cancel() => Navigator.of(context).pop();

    return PopScope<CastRequest>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stop();
      },
      child: AlertDialog(
        title: Text(locals.receiveCast),
        content: _failed
            ? Text(locals.castFailed)
            : _receiver == null
            ? const Center(heightFactor: 2, child: CircularProgressIndicator())
            : Text(locals.castWaiting),
        actions: [
          Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (!isOk(
                event.logicalKey,
                physicalKeyboardKey: event.physicalKey,
              )) {
                return KeyEventResult.ignored;
              }
              // Close on release so the underlying TV button can't reopen the dialog.
              if (event is KeyUpEvent) cancel();
              return KeyEventResult.handled;
            },
            child: TextButton(
              autofocus: true,
              onPressed: cancel,
              child: Text(locals.cancel),
            ),
          ),
        ],
      ),
    );
  }
}
