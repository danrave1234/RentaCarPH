import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile_model.dart';

class Attachment {
  final String name, mime;
  final String? path;
  final Uint8List bytes;
  Attachment._(this.name, this.mime, this.bytes, this.path);

  static Future<Attachment?> choose({ImageSource? imageSource}) async {
    final String name;
    final String? path;
    final Uint8List bytes;
    if (imageSource != null) {
      final image = await ImagePicker().pickImage(
        source: imageSource,
        maxWidth: 2400,
        imageQuality: 90,
      );
      if (image == null) return null;
      name = image.name;
      path = image.path;
      bytes = await image.readAsBytes();
    } else {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      );
      if (file == null) return null;
      name = file.name;
      path = file.path;
      bytes = await file.readAsBytes();
    }
    final mime = switch (bytes) {
      [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
      [0x89, 0x50, 0x4e, 0x47, ...] => 'image/png',
      [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] =>
        'image/webp',
      [0x25, 0x50, 0x44, 0x46, ...] when imageSource == null =>
        'application/pdf',
      _ => throw FormatException(
        imageSource == null
            ? 'Choose a JPEG, PNG, WebP or PDF file.'
            : 'Choose a JPEG, PNG or WebP image.',
      ),
    };
    return Attachment._(name, mime, bytes, path);
  }
}

class SupabaseService {
  final SupabaseClient client;
  SupabaseService(this.client);
  String get uid => client.auth.currentUser!.id;
  Stream<List<Json>> watchVehicles() =>
      client.from('vehicles').stream(primaryKey: ['id']);

  Stream<List<Json>> watch(
    String table,
    String column,
    String value, {
    String order = 'created_at',
  }) => client
      .from(table)
      .stream(primaryKey: ['id'])
      .eq(column, value)
      .order(order, ascending: false);

  Future<void> uploadAndRecord(
    String bucket,
    Attachment file,
    Future<void> Function(String) record,
  ) async {
    final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$uid/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          file.bytes,
          fileOptions: FileOptions(contentType: file.mime),
        );
    try {
      await record(path);
    } on PostgrestException catch (error) {
      // A PostgreSQL rejection rolls back the row. Keep the object on
      // transport errors where the registration may actually have committed.
      if (RegExp(r'^[A-Z0-9]{5}$').hasMatch(error.code ?? '')) {
        try {
          await client.storage.from(bucket).remove([path]);
        } on StorageException {
          // Surface the registration error even when cleanup is unavailable.
        }
      }
      rethrow;
    }
  }

  Future<String> signedUrl(String bucket, String path) =>
      client.storage.from(bucket).createSignedUrl(path, 120);
}
