import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/settings/views/tv/components/manage_server_inner.dart';
import 'package:flickloft/utils/views/tv/components/tv_button.dart';
import 'package:flickloft/utils/views/tv/components/tv_overscan.dart';
import 'package:flickloft/welcome_wizard/states/welcome_wizard.dart';

import '../../../../settings/models/db/server.dart';
import '../../../../settings/states/server_list_settings.dart';

@RoutePage()
class TvWelcomeWizardScreen extends StatelessWidget {
  const TvWelcomeWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    var locals = AppLocalizations.of(context)!;
    ColorScheme colors = Theme.of(context).colorScheme;
    TextTheme textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: TvOverscan(
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (context) => WelcomeWizardCubit(null)),
            BlocProvider(
              create: (context) => ServerListSettingsCubit(
                const ServerListSettingsState(publicServers: [], dbServers: []),
                context.read<AppCubit>(),
              ),
            ),
          ],
          child: BlocListener<ServerListSettingsCubit, ServerListSettingsState>(
            listener: (context, state) {
              context.read<WelcomeWizardCubit>().getSelectedServer();
            },
            child: BlocBuilder<WelcomeWizardCubit, Server?>(
              builder: (context, server) {
                return DefaultTextStyle(
                  style: textTheme.bodyLarge!,
                  child: Column(
                    children: [
                      Text(locals.wizardIntro, style: textTheme.titleLarge),
                      const Expanded(child: TvManageServersInner()),
                      TvButton(
                        unfocusedColor: server == null ? colors.surface : null,
                        onPressed: server != null
                            ? (context) {
                                AutoRouter.of(
                                  context,
                                ).replace(const TvHomeRoute());
                              }
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(
                            locals.startUsingFlickloft,
                            style: textTheme.titleLarge!.copyWith(
                              color: server == null
                                  ? Colors.white.withValues(alpha: 0.5)
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
