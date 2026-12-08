import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachment_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/repositories/auth_repository.dart';

class KycVerificationScreen extends StatelessWidget {
  const KycVerificationScreen({super.key});
  static const types = {
    'drivers_license': "Driver's License",
    'valid_id': 'Valid ID',
  };
  @override
  Widget build(BuildContext context) {
    final repo = context.read<AuthRepository>();
    return HeaderScaffold(
      maxBodyWidth: ResponsiveFrame.formWidth,
      header: const CurvedCrimsonHeader(
        'Document Verification',
        back: true,
        compact: true,
        actions: MainHeaderActions(),
      ),
      body: ResponsiveListView(
        children: [
          LiveSection<Profile>(
            load: repo.profile,
            skeleton: const DocumentRowSkeleton(),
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
                    const Text('JPEG, PNG or PDF, up to 10 MB'),
                    gap,
                    ActionButton(
                      'Upload ${t.value}',
                      TablerIcons.file_upload,
                      () async {
                        final file = await pickAttachment(context, kyc: true);
                        if (file == null) return;
                        await repo.submitDocument(t.key, file);
                        if (context.mounted) {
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
            skeleton: const DocumentRowSkeleton(),
            builder: (docs) => Column(
              children: [
                if (docs.isEmpty)
                  const FeedbackState(
                    'Your uploaded documents will appear here.',
                    icon: TablerIcons.file_description,
                  ),
                for (final d in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(TablerIcons.file_description, color: red),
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
