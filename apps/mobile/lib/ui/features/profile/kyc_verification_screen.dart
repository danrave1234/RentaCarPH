import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachment_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../view_models/renter_view_models.dart';

class KycVerificationScreen extends StatefulWidget {
  const KycVerificationScreen({super.key});
  @override
  State<KycVerificationScreen> createState() => _KycVerificationScreenState();
}

class _KycVerificationScreenState extends State<KycVerificationScreen> {
  static const types = {
    'drivers_license': "Driver's License",
    'valid_id': 'Valid ID',
  };
  late Timer refresh;
  @override
  void initState() {
    super.initState();
    refresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        context.read<AccountViewModel>().refresh();
      }
    });
  }

  @override
  void dispose() {
    refresh.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AuthRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Document Verification')),
      body: ListView(
        padding: inset,
        children: [
          LiveSection<Profile>(
            load: repo.profile,
            builder: (p) => Panel(
              color: rose,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Identity verification'),
                  gap,
                  StatusPill(
                    p.status,
                    label: p.status == 'pending' ? 'Pending Review' : null,
                  ),
                  if (p.rejection != null) Text(p.rejection!),
                  gap,
                  const Text(
                    'Upload a clear copy of both documents to verify your renter account.',
                  ),
                ],
              ),
            ),
          ),
          gap,
          for (final t in types.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(t.value),
                    const Text('JPEG, PNG or PDF'),
                    gap,
                    ActionButton(
                      'Upload ${t.value}',
                      Icons.upload_file,
                      () async {
                        final file = await pickAttachment(context);
                        if (file == null) return;
                        await repo.submitDocument(t.key, file);
                        if (context.mounted) {
                          context.read<AccountViewModel>().refresh();
                          notice(context, '${t.value} submitted for review.');
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          gap,
          const SectionTitle('Uploaded documents'),
          gap,
          LiveSection<List<VerificationDocument>>(
            load: repo.documents,
            builder: (docs) => Column(
              children: [
                if (docs.isEmpty)
                  const FeedbackState(
                    'Your uploaded documents will appear here.',
                    icon: Icons.description_outlined,
                  ),
                for (final d in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined, color: red),
                    title: Text(d.name),
                    subtitle: Text(
                      [types[d.type] ?? d.type, ?d.reason].join(' · '),
                    ),
                    trailing: StatusPill(
                      d.status,
                      label: d.status == 'pending' ? 'Pending Review' : null,
                    ),
                    onTap: () async {
                      try {
                        final url = await repo.documentUrl(d.path);
                        if (!await launchUrl(
                          Uri.parse(url),
                          mode: LaunchMode.externalApplication,
                        )) {
                          throw const FormatException(
                            'Could not open this document.',
                          );
                        }
                      } catch (e) {
                        if (context.mounted) notice(context, friendly(e));
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
