import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/widgets/update_dialog.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';

class _TestUpdater extends AppUpdateService {
  final download = Completer<String>();
  int downloads = 0;
  final installAttempts = <String>[];

  @override
  Future<String> downloadApk(
    String url, {
    required void Function(int received, int total) onProgress,
    int expectedSize = 0,
  }) {
    downloads++;
    onProgress(expectedSize ~/ 2, expectedSize);
    return download.future;
  }

  @override
  Future<void> installApk(String filePath) async {
    installAttempts.add(filePath);
    if (installAttempts.length == 1) throw StateError('Installer unavailable');
  }
}

void main() {
  testWidgets(
    'shows progress and retries installer handoff without downloading again',
    (tester) async {
      final updater = _TestUpdater();
      const update = AppUpdateInfo(
        version: '1.1.0',
        tagName: 'v1.1.0',
        title: 'December update',
        notes: 'Improved booking confirmations.',
        downloadUrl: 'https://github.com/example/mobile.apk',
        sizeBytes: 2097152,
        publishedAt: null,
      );
      await tester.pumpWidget(
        Provider<AppUpdateService>.value(
          value: updater,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showAppUpdateSheet(context, update, '1.0.1'),
                  child: const Text('Check'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(find.text(update.notes), findsOneWidget);
      await tester.tap(find.text('Download & Install'));
      await tester.pump();
      expect(find.text('50%  ·  1.0 MB / 2.0 MB'), findsOneWidget);
      updater.download.complete('/cache/RentaCarPH-update.apk');
      await tester.pumpAndSettle();
      expect(find.text('Open in Browser'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(updater.downloads, 1);
      expect(
        updater.installAttempts,
        List.filled(2, '/cache/RentaCarPH-update.apk'),
      );
      expect(find.text('Update Available'), findsNothing);
    },
  );
}
