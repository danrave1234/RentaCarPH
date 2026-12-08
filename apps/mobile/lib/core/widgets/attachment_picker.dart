import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/supabase_service.dart';
import '../theme/app_theme.dart';
import 'avatar_cropper.dart';
import 'common.dart';

Future<Attachment?> pickAvatarAttachment(BuildContext context) async {
  final photo = await _pickFromSource(context, photoOnly: true, kyc: false);
  if (photo == null || !context.mounted) return null;
  return cropAvatarImage(context, photo);
}

Future<Attachment?> pickAttachment(
  BuildContext context, {
  bool photoOnly = false,
  bool kyc = false,
}) async {
  while (true) {
    if (!context.mounted) return null;
    final file = await _pickFromSource(context, photoOnly: photoOnly, kyc: kyc);
    if (file == null || !context.mounted) return null;
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AttachmentPreview(file),
    );
    if (confirm == null) return null;
    if (confirm) return file;
  }
}

Future<Attachment?> _pickFromSource(
  BuildContext context, {
  required bool photoOnly,
  required bool kyc,
}) async {
  final source = await _chooseSource(context, photoOnly, kyc);
  if (source == null || !context.mounted) return null;
  return Attachment.choose(
    kyc: kyc,
    imageSource: switch (source) {
      'camera' => ImageSource.camera,
      'gallery' => ImageSource.gallery,
      _ => null,
    },
  );
}

Future<String?> _chooseSource(BuildContext context, bool photoOnly, bool kyc) =>
    showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionTitle('Choose a file'),
              ListTile(
                leading: const Icon(TablerIcons.camera),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(sheet, 'camera'),
              ),
              ListTile(
                leading: const Icon(TablerIcons.library_photo),
                title: const Text('Photo library'),
                onTap: () => Navigator.pop(sheet, 'gallery'),
              ),
              if (!photoOnly)
                ListTile(
                  leading: const Icon(TablerIcons.file_upload),
                  title: Text(
                    kyc
                        ? 'Browse JPEG, PNG or PDF'
                        : 'Browse JPEG, PNG, WebP or PDF',
                  ),
                  onTap: () => Navigator.pop(sheet, 'file'),
                ),
            ],
          ),
        ),
      ),
    );

class _AttachmentPreview extends StatelessWidget {
  final Attachment file;
  const _AttachmentPreview(this.file);

  @override
  Widget build(BuildContext context) {
    final bytes = file.bytes.length;
    final path = file.path;
    final size = switch (bytes) {
      < 1024 => '$bytes B',
      < 1048576 => '${(bytes / 1024).toStringAsFixed(1)} KB',
      _ => '${(bytes / 1048576).toStringAsFixed(1)} MB',
    };
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Upload preview'),
            gap,
            Panel(
              color: rose,
              child: Column(
                children: [
                  if (file.mime == 'application/pdf')
                    const Icon(
                      TablerIcons.file_type_pdf,
                      size: 48,
                      color: red,
                    )
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: path != null
                          ? Image.file(
                              File(path),
                              cacheWidth: 1080,
                              height: 200,
                              fit: BoxFit.contain,
                            )
                          : Image.memory(
                              file.bytes,
                              cacheWidth: 1080,
                              height: 200,
                              fit: BoxFit.contain,
                            ),
                    ),
                  gap,
                  Text(file.name, textAlign: TextAlign.center),
                  Text(size),
                ],
              ),
            ),
            gap,
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm Upload'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
  }
}
