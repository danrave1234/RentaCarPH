import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/update_dialog.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/app_update_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final service = context.read<AppUpdateService>();
  late final version = service.currentVersion();

  Future<void> check() async {
    final result = await service.checkForUpdate(force: true);
    if (!mounted) return;
    if (result.hasUpdate) {
      await showAppUpdateSheet(context, result.latest!, result.currentVersion);
    } else {
      notice(
        context,
        "You're on the latest version (v${result.currentVersion}).",
      );
    }
  }

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader(
      'Settings',
      back: true,
      compact: true,
      actions: MainHeaderActions(),
    ),
    body: ResponsiveListView(
      children: [
        Panel(
          child: ValueListenableBuilder(
            valueListenable: service.latestResult,
            builder: (_, result, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('App Version & Updates'),
                FutureBuilder<String>(
                  future: version,
                  initialData: result?.currentVersion,
                  builder: (_, snapshot) => Text(
                    snapshot.hasData
                        ? 'RentaCarPH v${snapshot.requireData}'
                        : 'RentaCarPH',
                  ),
                ),
                if (AppUpdateService.supported) ...[
                  gap,
                  if (result != null && result.hasUpdate) ...[
                    Text('Update available: v${result.latest!.version}'),
                    gap,
                    FilledButton.icon(
                      onPressed: () => showAppUpdateSheet(
                        context,
                        result.latest!,
                        result.currentVersion,
                      ),
                      icon: const Icon(Icons.system_update),
                      label: Text('Update to v${result.latest!.version}'),
                    ),
                  ] else
                    Text(
                      result == null ? 'Updates not checked yet' : 'Up to date',
                    ),
                  gap,
                  ActionButton('Check for Updates', Icons.refresh, check),
                ],
              ],
            ),
          ),
        ),
        gap,
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Document Verification'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/profile/kyc'),
        ),
        ListTile(
          leading: const Icon(Icons.notifications_none),
          title: const Text('Notifications'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/notifications'),
        ),
        ListTile(
          leading: const Icon(Icons.slideshow_outlined),
          title: const Text('View App Introduction'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/onboarding', extra: true),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () async {
            try {
              await context.read<AuthRepository>().signOut();
            } catch (error) {
              if (context.mounted) notice(context, friendly(error));
            }
          },
        ),
      ],
    ),
  );
}
