import 'package:flickloft/settings/models/errors/cannot_add_server_error.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';

class WrongThumbnailUrl extends CannotAddServerError {
  WrongThumbnailUrl({super.error = 'Wrong thumbnail url'});

  @override
  String getLabel(AppLocalizations locals) {
    return locals.wrongThumbnailConfiguration;
  }
}
