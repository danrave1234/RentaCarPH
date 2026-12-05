import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachment_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../view_models/renter_view_models.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  Future<void> edit(BuildContext context, Profile profile) async {
    var name = profile.name, phone = profile.phone, address = profile.address;
    final saved = await showModalBottomSheet<bool>(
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
    if (saved == true && context.mounted) {
      context.read<AccountViewModel>().refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AuthRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: inset,
        children: [
          LiveSection<Profile>(
            load: repo.profile,
            builder: (p) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: roseTint,
                        foregroundImage: p.avatar == null
                            ? null
                            : NetworkImage(p.avatar!),
                        onForegroundImageError: p.avatar == null
                            ? null
                            : (_, _) {},
                        child: Text(
                          p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                          style: const TextStyle(fontSize: 30, color: red),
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
                          if (context.mounted) {
                            context.read<AccountViewModel>().refresh();
                          }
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
                gap,
                ListTile(
                  tileColor: rose,
                  leading: const Icon(Icons.badge_outlined, color: red),
                  title: const Text('Document Verification'),
                  subtitle: const Text('Driver’s license and valid ID'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/profile/kyc'),
                ),
              ],
            ),
          ),
          gap,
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
