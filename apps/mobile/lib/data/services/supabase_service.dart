import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile_model.dart';

class Attachment {
  static const maxBytes = 10 * 1024 * 1024;
  static const _kycExtensions = ['jpg', 'jpeg', 'png', 'pdf'];
  static const _kycError = 'Choose a JPEG, PNG or PDF file.';
  final String name, mime;
  final String? path;
  final Uint8List bytes;
  Attachment._(this.name, this.mime, this.bytes, this.path);

  factory Attachment.fromBytes({
    required String name,
    required String mime,
    required Uint8List bytes,
  }) {
    _checkSize(bytes.length);
    return Attachment._(name, mime, bytes, null);
  }

  static void _checkSize(int size) {
    if (size == 0) throw const FormatException('This file is empty.');
    if (size > maxBytes) {
      throw const FormatException('File must be 10 MB or smaller.');
    }
  }

  static void _checkKycName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 ||
        !_kycExtensions.contains(name.substring(dot + 1).toLowerCase())) {
      throw const FormatException(_kycError);
    }
  }

  void _validateKyc() {
    _checkKycName(name);
    if (!const {'image/jpeg', 'image/png', 'application/pdf'}.contains(mime)) {
      throw const FormatException(_kycError);
    }
  }

  static Future<Attachment?> choose({
    ImageSource? imageSource,
    bool kyc = false,
  }) async {
    final String name;
    final String? path;
    final int? size;
    final Stream<List<int>> Function() openRead;
    if (imageSource != null) {
      final image = await ImagePicker().pickImage(
        source: imageSource,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 90,
      );
      if (image == null) return null;
      name = image.name;
      path = image.path;
      size = await image.length();
      openRead = image.openRead;
    } else {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: kyc ? _kycExtensions : [..._kycExtensions, 'webp'],
      );
      if (file == null) return null;
      name = file.name;
      path = file.path;
      size = await file.length();
      openRead = file.readAsByteStream;
    }
    if (kyc) _checkKycName(name);
    if (size != null) _checkSize(size);
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in openRead()) {
      _checkSize(buffer.length + chunk.length);
      buffer.add(chunk);
    }
    final bytes = buffer.takeBytes();
    final mime = switch (bytes) {
      [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
      [0x89, 0x50, 0x4e, 0x47, ...] => 'image/png',
      [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] =>
        'image/webp',
      [0x25, 0x50, 0x44, 0x46, ...] when imageSource == null =>
        'application/pdf',
      _ => throw FormatException(
        kyc
            ? _kycError
            : imageSource == null
            ? 'Choose a JPEG, PNG, WebP or PDF file.'
            : 'Choose a JPEG, PNG or WebP image.',
      ),
    };
    final attachment = Attachment._(name, mime, bytes, path);
    if (kyc) attachment._validateKyc();
    return attachment;
  }
}

class SupabaseService {
  final SupabaseClient client;
  SupabaseService(this.client);
  String? get currentUserId => client.auth.currentUser?.id;
  String get uid => currentUserId!;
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
    Future<void> Function(String) record, {
    String? folder,
  }) async {
    Attachment._checkSize(file.bytes.length);
    if (bucket == 'avatars' && file.bytes.length > 5 * 1024 * 1024) {
      throw const FormatException('Profile photos must be 5 MB or smaller.');
    }
    if (bucket == 'kyc-documents' || bucket == 'incident-evidence') {
      file._validateKyc();
    }
    final extension = switch (file.mime) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      'application/pdf'
          when bucket != 'avatars' && bucket != 'handover-photos' =>
        'pdf',
      _ => throw const FormatException('Unsupported attachment type.'),
    };
    final base = file.name
        .split('.')
        .first
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeName = bucket == 'avatars'
        ? 'avatar.$extension'
        : '${base.length > 100 ? base.substring(0, 100) : base}.$extension';
    final directory = folder == null ? uid : '$uid/$folder';
    final path =
        '$directory/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          file.bytes,
          fileOptions: FileOptions(
            contentType: file.mime,
            cacheControl: bucket == 'avatars' ? '86400' : '0',
          ),
        );
    try {
      await record(path);
    } on PostgrestException catch (error) {
      // A PostgreSQL rejection rolls back the row. Keep the object on
      // transport errors where the registration may actually have committed.
      final code = error.code ?? '';
      if (RegExp(r'^[A-Z0-9]{5}$').hasMatch(code) &&
          !code.startsWith('08') &&
          code != '40003') {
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
