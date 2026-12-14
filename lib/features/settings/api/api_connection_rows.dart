import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/llm/transport/llm_protocol.dart';
import '../../../core/models/api_config.dart';
import '../../../core/services/api_connection_tester.dart';
import '../../../core/utils/error_format.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_error_block.dart';
import '../../../shared/widgets/glaze_spinner.dart';
import '../../../shared/widgets/glaze_toast.dart';
import '../../../shared/widgets/menu_group.dart';
import 'api_connection_probe.dart';

/// What a connection is called where only one line is shown.
String apiConfigLabel(ApiConfig config) {
  if (config.name.isNotEmpty) return config.name;
  if (config.model.isNotEmpty) return config.model;
  return 'unnamed_entry'.tr();
}

/// Which connection chat runs on, and whether it answers.
class ApiConnectionRows extends StatelessWidget {
  const ApiConnectionRows({
    super.key,
    required this.config,
    required this.probe,
    required this.onSwitch,
  });

  final ApiConfig config;
  final ApiConnectionProbe probe;
  final VoidCallback onSwitch;

  Future<void> _test(BuildContext context) async {
    if (!probe.canConnect) {
      GlazeToast.show(context, 'settings_err_endpoint_key'.tr());
      return;
    }
    final result = await probe.test();
    if (!context.mounted || result is! ApiTestSuccess) return;
    final adopted = probe.adoptResolvedEndpoint();
    GlazeToast.show(
      context,
      adopted == null
          ? result.message
          : 'settings_endpoint_autofixed'.tr(namedArgs: {'url': adopted}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(config.endpoint)?.host ?? '';
    final error = probe.statusError;
    return MenuGroup(
      items: [
        MenuItem(
          label: apiConfigLabel(config),
          subtitle: [
            LlmProtocol.labels[config.protocol] ?? config.protocol,
            if (host.isNotEmpty) host,
          ].join(' · '),
          trailing: Icon(
            Icons.unfold_more_rounded,
            size: 20,
            color: context.cs.onSurfaceVariant,
          ),
          onTap: onSwitch,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MenuItem(
              label: 'btn_test_connection'.tr(),
              subtitle: switch (probe.status) {
                ApiConnectionStatus.idle => null,
                ApiConnectionStatus.connecting => 'conn_status_connecting'.tr(),
                ApiConnectionStatus.connected => 'conn_status_connected'.tr(),
                ApiConnectionStatus.failed => 'conn_status_failed'.tr(),
              },
              trailing: switch (probe.status) {
                ApiConnectionStatus.idle => Icon(
                  Icons.wifi_tethering_rounded,
                  size: 20,
                  color: context.cs.onSurfaceVariant,
                ),
                ApiConnectionStatus.connecting => const SizedBox.square(
                  dimension: 20,
                  child: GlazeSpinner(),
                ),
                ApiConnectionStatus.connected => Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: context.cs.primary,
                ),
                ApiConnectionStatus.failed => Icon(
                  Icons.error_outline_rounded,
                  size: 20,
                  color: context.cs.error,
                ),
              },
              onTap: () => _test(context),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: GlazeErrorBlock(message: formatError(error)),
              ),
          ],
        ),
      ],
    );
  }
}
