import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/glaze_action_button.dart';
import '../../character_list/widgets/library_message.dart';
import '../catalog_provider.dart';
import '../janitor_account_provider.dart';
import '../services/janitor_webview_proxy.dart';
import 'janitor_login_sheet.dart';

/// Stands in for the catalog's error line when JanitorAI kept answering 401 —
/// usually a stale account session the refresh could not save, seen mostly
/// behind VPNs.
///
/// The dead session is dropped before the login sheet opens: left in place, the
/// login page would find the old token, count it as a successful sign-in and
/// close at once. Dropping it alone often brings the feed back, so the catalog
/// reloads even when the user closes the sheet without logging in (a successful
/// login reloads it itself).
class JanitorSessionExpiredState extends ConsumerStatefulWidget {
  const JanitorSessionExpiredState({super.key});

  @override
  ConsumerState<JanitorSessionExpiredState> createState() =>
      _JanitorSessionExpiredStateState();
}

class _JanitorSessionExpiredStateState
    extends ConsumerState<JanitorSessionExpiredState> {
  bool _busy = false;

  Future<void> _relogin() async {
    setState(() => _busy = true);
    await ref.read(janitorAccountProvider.notifier).setUserName(null);
    await JanitorWebViewProxy.instance.logout();
    if (!mounted) return;
    await showJanitorLoginSheet(context);
    if (!ref.read(janitorAccountProvider).isLoggedIn) {
      await ref.read(catalogProvider.notifier).search(reset: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return LibraryMessage(
      icon: Icons.key_off_rounded,
      title: 'catalog_janitor_session_expired_title'.tr(),
      hint: 'catalog_janitor_browse_session_expired'.tr(),
      action: GlazeActionButton(
        icon: Icons.login_rounded,
        label: 'catalog_janitor_session_expired_login'.tr(),
        tone: GlazeActionTone.primary,
        busy: _busy,
        onTap: _relogin,
      ),
    );
  }
}
