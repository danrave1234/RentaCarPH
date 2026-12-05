import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachment_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/update_dialog.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/app_update_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  Widget _initial(Profile p) => CircleAvatar(
    backgroundColor: roseTint,
    child: Text(
      p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
      style: const TextStyle(fontSize: 30, color: red),
    ),
  );

  Future<void> edit(BuildContext context, Profile profile) async {
    var name = profile.name, phone = profile.phone, address = profile.address;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          24 + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Edit profile'),
            gap,
            TextFormField(
              initialValue: name,
              onChanged: (s) => name = s,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            gap,
            TextFormField(
              initialValue: phone,
              onChanged: (s) => phone = s,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile Number'),
            ),
            gap,
            TextFormField(
              initialValue: address,
              onChanged: (s) => address = s,
              decoration: const InputDecoration(labelText: 'Address'),
            ),
            gap,
            ActionButton('Save changes', Icons.check, () async {
              if (name.trim().isEmpty) {
                throw const FormatException('Enter your full name.');
              }
              await sheet.read<AuthRepository>().save(name, phone, address);
              if (sheet.mounted) Navigator.pop(sheet, true);
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AuthRepository>();
    return HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'My Profile',
        subtitle: 'Manage your renter account and verification.',
      ),
      body: ListView(
        padding: inset,
        children: [
          LiveSection<Profile>(
            load: repo.profile,
            skeleton: const ProfileCardSkeleton(),
            builder: (p) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  child: Column(
                    children: [
                      ClipOval(
                        child: SizedBox.square(
                          dimension: 80,
                          child: p.avatar == null
                              ? _initial(p)
                              : Image(
                                  image: CachedNetworkImageProvider(p.avatar!),
                                  fit: BoxFit.cover,
                                  frameBuilder: (_, child, frame, syncLoad) =>
                                      syncLoad || frame != null
                                      ? child
                                      : const ShimmerBox(
                                          height: 80,
                                          radius: 40,
                                        ),
                                  errorBuilder: (_, _, _) => _initial(p),
                                ),
                        ),
                      ),
                      gap,
                      SectionTitle(p.name),
                      Text(p.email),
                      gap,
                      StatusPill(
                        p.status,
                        label: p.status == 'pending' ? 'Pending Review' : null,
                      ),
                      gap,
                      ActionButton(
                        'Change avatar',
                        Icons.photo_camera_outlined,
                        () async {
                          final file = await pickAttachment(
                            context,
                            photoOnly: true,
                          );
                          if (file == null) return;
                          await repo.avatar(file);
                        },
                      ),
                    ],
                  ),
                ),
                gap,
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Account details'),
                      gap,
                      Text(p.phone.isEmpty ? 'Add mobile number' : p.phone),
                      Text(p.address.isEmpty ? 'Add address' : p.address),
                      TextButton.icon(
                        onPressed: () => edit(context, p),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit profile'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          gap,
          ListTile(
            tileColor: rose,
            leading: const Icon(Icons.badge_outlined, color: red),
            title: const Text('Document Verification'),
            subtitle: const Text('Driver’s license and valid ID'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/profile/kyc'),
          ),
          gap,
          if (AppUpdateService.supported) ...[const _AppUpdatesPanel(), gap],
          TextButton.icon(
            onPressed: () async {
              try {
                await repo.signOut();
              } catch (e) {
                if (context.mounted) notice(context, friendly(e));
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _AppUpdatesPanel extends StatefulWidget {
  const _AppUpdatesPanel();
  @override
  State<_AppUpdatesPanel> createState() => _AppUpdatesPanelState();
}

class _AppUpdatesPanelState extends State<_AppUpdatesPanel> {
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
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('App Updates'),
        FutureBuilder<String>(
          future: version,
          builder: (_, snapshot) => Text(
            snapshot.hasData
                ? 'RentaCarPH v${snapshot.requireData}'
                : 'RentaCarPH',
          ),
        ),
        gap,
        ActionButton('Check for Updates', Icons.system_update, check),
      ],
    ),
  );
}
