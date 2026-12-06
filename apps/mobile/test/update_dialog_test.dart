import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/widgets/update_dialog.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';

const _apkPath = '/cache/RentaCarPH-update.apk';
const _update = AppUpdateInfo(
  version: '1.1.0',
  tagName: 'v1.1.0',
  title: 'December update',
  notes: 'Improved booking confirmations.',
  downloadUrl: 'https://github.com/example/mobile.apk',
  sizeBytes: 2097152,
  publishedAt: null,
);

class _TestUpdater extends AppUpdateService {
  _TestUpdater({this.cachedPath, this.failFirstInstall = false});

  final String? cachedPath;
  final bool failFirstInstall;
  final download = Completer<String>();
  final downloads = <(String, int, String?, String?)>[];
  final installAttempts = <String>[];

  @override
  Future<String?> cachedApkPath(AppUpdateInfo update) async => cachedPath;

  @override
  Future<String> downloadApk(
    String url, {
    required void Function(int received, int total) onProgress,
    int expectedSize = 0,
    String? version,
    String? tagName,
  }) {
    downloads.add((url, expectedSize, version, tagName));
    onProgress(expectedSize ~/ 2, expectedSize);
    return download.future;
  }

  @override
  Future<void> installApk(String filePath) async {
    installAttempts.add(filePath);
    if (failFirstInstall && installAttempts.length == 1) {
      throw StateError('Installer unavailable');
    }
  }
}

Future<void> _openUpdateSheet(WidgetTester tester, _TestUpdater updater) async {
  await tester.pumpWidget(
    Provider<AppUpdateService>.value(
      value: updater,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppUpdateSheet(context, _update, '1.0.1'),
              child: const Text('Check'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Check'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'shows progress and retries installer handoff without downloading again',
    (tester) async {
      final updater = _TestUpdater(failFirstInstall: true);
      addTearDown(updater.dispose);
      await _openUpdateSheet(tester, updater);
      expect(find.text(_update.notes), findsOneWidget);
      await tester.tap(find.text('Download & Install'));
      await tester.pump();
      expect(find.text('50%  ·  1.0 MB / 2.0 MB'), findsOneWidget);
      updater.download.complete(_apkPath);
      await tester.pumpAndSettle();
      expect(find.text('Open in Browser'), findsOneWidget);
      await tester.tap(find.text('Retry Install'));
      await tester.pumpAndSettle();
      expect(updater.downloads, [
        (
          _update.downloadUrl,
          _update.sizeBytes,
          _update.version,
          _update.tagName,
        ),
      ]);
      expect(updater.installAttempts, [_apkPath, _apkPath]);
      expect(find.text('Install Update'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('reuses a cached APK after installer handoff and reopening', (
    tester,
  ) async {
    final updater = _TestUpdater(cachedPath: _apkPath);
    addTearDown(updater.dispose);
    await _openUpdateSheet(tester, updater);

    final install = find.text('Install Update');
    final ready = find.text('Downloaded · Ready to install');
    expect(ready, findsOneWidget);
    expect(find.text('Download & Install'), findsNothing);

    // The platform method completes when the installer opens. Cancelling it
    // leaves the sheet available to launch the installer again.
    await tester.tap(install);
    await tester.pumpAndSettle();
    expect(ready, findsOneWidget);
    await tester.tap(install);
    await tester.pumpAndSettle();
    expect(updater.installAttempts, [_apkPath, _apkPath]);
    expect(updater.downloads, isEmpty);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(ready, findsNothing);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(ready, findsOneWidget);
    await tester.tap(install);
    await tester.pumpAndSettle();
    expect(updater.installAttempts, List.filled(3, _apkPath));
    expect(updater.downloads, isEmpty);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
  });
}
