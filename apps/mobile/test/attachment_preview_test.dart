import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/repositories/auth_repository.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/profile/kyc_verification_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'fixtures/header_actions.dart';

final class _File extends PlatformFile {
  @override
  final String name;
  final Uint8List bytes;
  @override
  final String? path;
  final int? reportedSize;
  bool read = false;
  _File(this.name, this.bytes, {this.path, this.reportedSize});

  @override
  Future<int> length() async => reportedSize ?? bytes.length;

  @override
  Stream<Uint8List> readAsByteStream() {
    read = true;
    return Stream.value(bytes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Picker extends FilePickerPlatform {
  late PlatformFile selected;
  List<String>? extensions;
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    extensions = allowedExtensions;
    return selected;
  }
}

class _Auth extends Fake implements AuthRepository {
  final submitted = <Attachment>[];
  @override
  Stream<Profile> profile() => Stream.value(
    Profile.fromJson({
      'id': 'renter',
      'full_name': 'Alex',
      'email': 'test@example.com',
      'kyc_status': 'pending',
    }),
  );
  @override
  Stream<List<VerificationDocument>> documents() => Stream.value([]);
  @override
  Future<void> submitDocument(String type, Attachment file) async {
    expect(type, 'drivers_license');
    submitted.add(file);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('empty uploads are rejected', () {
    expect(
      () => Attachment.fromBytes(
        name: 'empty.png',
        mime: 'image/png',
        bytes: Uint8List(0),
      ),
      throwsFormatException,
    );
  });
  test(
    'size limit is inclusive and rejects oversized files before reading',
    () async {
      final original = FilePickerPlatform.instance;
      final picker = _Picker();
      FilePickerPlatform.instance = picker;
      addTearDown(() => FilePickerPlatform.instance = original);
      const limit = 10 * 1024 * 1024;
      final pdf = Uint8List(limit)..setAll(0, utf8.encode('%PDF'));
      final oversized = _File('large.pdf', pdf, reportedSize: limit + 1);
      picker.selected = oversized;
      final sizeError = isA<FormatException>().having(
        (e) => e.message,
        'message',
        'File must be 10 MB or smaller.',
      );
      await expectLater(Attachment.choose(), throwsA(sizeError));
      expect(oversized.read, isFalse);
      picker.selected = _File('limit.pdf', pdf);
      expect((await Attachment.choose())!.bytes.length, limit);
      picker.selected = _File(
        'underreported.pdf',
        Uint8List(limit + 1),
        reportedSize: 1,
      );
      await expectLater(Attachment.choose(), throwsA(sizeError));
    },
  );

  test(
    'KYC rejects WebP extensions and content at selection and upload',
    () async {
      final original = FilePickerPlatform.instance;
      final picker = _Picker();
      FilePickerPlatform.instance = picker;
      addTearDown(() => FilePickerPlatform.instance = original);
      final webp = Uint8List.fromList(utf8.encode('RIFF0000WEBP'));
      final wrongName = _File(
        'license.WEBP',
        Uint8List.fromList(utf8.encode('%PDF')),
      );
      picker.selected = wrongName;
      await expectLater(Attachment.choose(kyc: true), throwsFormatException);
      expect(wrongName.read, isFalse);
      expect(picker.extensions, ['jpg', 'jpeg', 'png', 'pdf']);
      picker.selected = _File('license.jpg', webp);
      await expectLater(Attachment.choose(kyc: true), throwsFormatException);
      final ordinaryAttachment = (await Attachment.choose())!;
      expect(ordinaryAttachment.mime, 'image/webp');
      final db = SupabaseService(
        SupabaseClient('https://example.test', 'test-key'),
      );
      addTearDown(db.client.dispose);
      await expectLater(
        db.uploadAndRecord(
          'kyc-documents',
          ordinaryAttachment,
          (_) => fail('Unexpected upload'),
        ),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'KYC previews the selected image, changes to PDF, and uploads only on confirmation',
    (tester) async {
      final original = FilePickerPlatform.instance;
      final picker = _Picker();
      FilePickerPlatform.instance = picker;
      addTearDown(() => FilePickerPlatform.instance = original);
      final auth = _Auth();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: auth),
            ...headerActionProviders(),
          ],
          child: const MaterialApp(home: KycVerificationScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final upload = find.text("Upload Driver's License");
      await tester.ensureVisible(upload);
      // The upload button shows a progress indicator while a picker is open.
      Future<void> tapSheetAction(Finder action) async {
        await tester.tap(action);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tapSheetAction(upload);
      final image = File('assets/images/logo-crimson.png');
      picker.selected = _File(
        'license.png',
        image.readAsBytesSync(),
        path: image.path,
      );
      final browse = find.textContaining('Browse JPEG');
      await tapSheetAction(browse);
      expect(find.text('license.png'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is ResizeImage &&
              (w.image as ResizeImage).width == 1080 &&
              (w.image as ResizeImage).imageProvider is FileImage,
        ),
        findsOneWidget,
      );
      expect(auth.submitted, isEmpty);

      await tapSheetAction(find.text('Change'));
      expect(browse, findsOneWidget);
      picker.selected = _File(
        'license.pdf',
        Uint8List.fromList(utf8.encode('%PDF-1.7')),
      );
      await tapSheetAction(browse);
      expect(find.byIcon(TablerIcons.file_type_pdf), findsOneWidget);
      expect(find.text('license.pdf'), findsOneWidget);
      expect(find.text('8 B'), findsOneWidget);
      expect(auth.submitted, isEmpty);
      await tester.tap(find.text('Confirm Upload'));
      await tester.pumpAndSettle();
      expect(auth.submitted.single.name, 'license.pdf');

      await tapSheetAction(upload);
      await tapSheetAction(browse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(auth.submitted, hasLength(1));
    },
  );
}
