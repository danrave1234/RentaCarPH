import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/supabase_service.dart';
import 'common.dart';

Future<Attachment?> pickAttachment(
  BuildContext context, {
  bool photoOnly = false,
}) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SectionTitle('Choose a file'),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(sheet, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photo library'),
            onTap: () => Navigator.pop(sheet, 'gallery'),
          ),
          if (!photoOnly)
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Browse JPEG, PNG or PDF'),
              onTap: () => Navigator.pop(sheet, 'file'),
            ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return Attachment.choose(
    imageSource: switch (source) {
      'camera' => ImageSource.camera,
      'gallery' => ImageSource.gallery,
      _ => null,
    },
  );
}
