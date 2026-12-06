import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'RentaCarPH',
      packageName: 'ph.rentacar.rentacarph_mobile',
      version: '1.0.1',
      buildNumber: '2',
      buildSignature: '',
    ),
  );

  group('isNewerVersion', () {
    for (final (remote, installed, newer) in [
      ('2.0.0', '1.99.99', true),
      ('1.1.0', '1.0.9', true),
      ('1.0.2', '1.0.1', true),
      ('v1.0.10', '1.0.9', true),
      ('V1.2.3+42', 'v1.2.2+54', true),
      ('1.0.1', '1.0.1', false),
      ('v1.0.1+3', '1.0.1+2', false),
      ('1.0.9', '1.1.0', false),
      ('latest', '1.1.0', false),
    ]) {
      test('$remote compared with $installed', () {
        expect(AppUpdateService.isNewerVersion(remote, installed), newer);
      });
    }
  });

  final otherApk = {
    'name': 'mobile.apk',
    'browser_download_url': 'https://github.com/example/mobile.apk',
    'size': 100,
  };
  final release = {
    'tag_name': 'v1.2.3',
    'name': 'Cebu update',
    'body': 'Faster rentals 🚗',
    'published_at': '2026-12-01T00:00:00Z',
    'assets': [
      {'name': 'checksums.txt'},
      otherApk,
      {
        'name': 'RentaCarPH-android.apk',
        'browser_download_url': 'https://github.com/example/preferred.apk',
        'size': 37000123,
      },
    ],
  };

  test(
    'parses GitHub release, prefers branded APK and caches successful checks',
    () async {
      var requests = 0;
      final service = AppUpdateService(
        createClient: () => MockClient((request) async {
          requests++;
          expect(request.url.toString(), AppUpdateService.latestReleaseApi);
          expect(request.headers['Accept'], 'application/vnd.github+json');
          expect(request.headers['User-Agent'], 'RentaCarPH-Android');
          return http.Response.bytes(utf8.encode(jsonEncode(release)), 200);
        }),
      );
      final result = await service.checkForUpdate();
      expect(service.latestResult.value, same(result));
      expect(result.currentVersion, '1.0.1');
      expect(result.hasUpdate, isTrue);
      final latest = result.latest!;
      expect(latest.version, '1.2.3');
      expect(latest.tagName, 'v1.2.3');
      expect(latest.title, 'Cebu update');
      expect(latest.notes, 'Faster rentals 🚗');
      expect(latest.downloadUrl, 'https://github.com/example/preferred.apk');
      expect(latest.sizeBytes, 37000123);
      expect(latest.publishedAt, DateTime.utc(2026, 12, 1));
      await service.checkForUpdate();
      expect(requests, 1);
      final refreshed = await service.checkForUpdate(force: true);
      expect(service.latestResult.value, same(refreshed));
      expect(requests, 2);
    },
  );

  test(
    'retries after missing asset and accepts an alternatively named APK',
    () async {
      var requests = 0;
      final service = AppUpdateService(
        createClient: () => MockClient((_) async {
          return http.Response(
            jsonEncode({
              'tag_name': 'v1.0.2',
              'assets': requests++ == 0 ? [] : [otherApk],
            }),
            200,
          );
        }),
      );
      await expectLater(service.checkForUpdate(), throwsFormatException);
      final result = await service.checkForUpdate();
      expect(result.hasUpdate, isTrue);
      expect(result.latest!.downloadUrl, otherApk['browser_download_url']);
    },
  );

  test('an older release with no assets still reports up to date', () async {
    final dir = await Directory.systemTemp.createTemp('rentacar-update-');
    addTearDown(() => dir.delete(recursive: true));
    final apk = await File('${dir.path}/RentaCarPH-update.apk').create();
    final metadata = await File('${dir.path}/RentaCarPH-update.meta.json')
        .create();
    final service = AppUpdateService(
      temporaryDirectory: () async => dir,
      createClient: () => MockClient(
        (_) async => http.Response('{"tag_name":"v1.0.0","assets":[]}', 200),
      ),
    );
    expect((await service.checkForUpdate()).hasUpdate, isFalse);
    expect(await apk.exists(), isFalse);
    expect(await metadata.exists(), isFalse);
  });

  test(
    'rejects unsafe APK links in releases and before each download hop',
    () async {
      const initial = 'https://github.com/releases/mobile.apk';
      final dir = await Directory.systemTemp.createTemp('rentacar-update-');
      addTearDown(() => dir.delete(recursive: true));
      for (final bad in [
        'http://github.com/mobile.apk',
        'https://github.com.example.test/mobile.apk',
        'https://github.com@example.test/mobile.apk',
      ]) {
        final requests = <String>[];
        final service = AppUpdateService(
          temporaryDirectory: () async => dir,
          createClient: () => MockClient((request) async {
            requests.add(request.url.toString());
            if (requests.last == AppUpdateService.latestReleaseApi) {
              return http.Response(
                jsonEncode({
                  'tag_name': 'v1.2.3',
                  'assets': [
                    {...otherApk, 'browser_download_url': bad},
                  ],
                }),
                200,
              );
            }
            return http.Response('', 302, headers: {'location': bad});
          }),
        );
        addTearDown(service.dispose);
        await expectLater(service.checkForUpdate(), throwsFormatException);
        await expectLater(
          service.downloadApk(bad, onProgress: (_, _) {}),
          throwsFormatException,
        );
        await expectLater(
          service.downloadApk(initial, onProgress: (_, _) {}),
          throwsFormatException,
        );
        expect(requests, [AppUpdateService.latestReleaseApi, initial]);
      }
    },
  );

  test(
    'follows validated relative and GitHub release asset redirects',
    () async {
      final dir = await Directory.systemTemp.createTemp('rentacar-redirect-');
      addTearDown(() => dir.delete(recursive: true));
      final urls = [
        'https://github.com/releases/mobile.apk',
        'https://github.com/releases/asset',
        'https://objects.githubusercontent.com/file',
        'https://release-assets.githubusercontent.com/file?signature=abc',
      ];
      var hop = 0;
      final service = AppUpdateService(
        temporaryDirectory: () async => dir,
        createClient: () => MockClient.streaming((request, _) async {
          expect(request.followRedirects, isFalse);
          expect(request.url.toString(), urls[hop++]);
          if (hop == urls.length) {
            return http.StreamedResponse(Stream.value([1]), 200);
          }
          return http.StreamedResponse(
            const Stream.empty(),
            307,
            headers: {'location': hop == 1 ? 'asset' : urls[hop]},
          );
        }),
      );
      addTearDown(service.dispose);
      final path = await service.downloadApk(urls.first, onProgress: (_, _) {});
      expect(await File(path).readAsBytes(), [1]);
      expect(hop, urls.length);
    },
  );

  test('cleans partial APK on failure, then streams progress and publishes the complete file', () async {
    final dir = await Directory.systemTemp.createTemp('rentacar-update-');
    addTearDown(() => dir.delete(recursive: true));
    final service = AppUpdateService(
      temporaryDirectory: () async => dir,
      createClient: () => MockClient.streaming(
        (_, _) async => http.StreamedResponse(
          Stream.fromIterable([
            [1],
            [2, 3],
          ]),
          200,
        ),
      ),
    );
    const url = 'https://github.com/example/mobile.apk';
    await expectLater(
      service.downloadApk(url, expectedSize: 4, onProgress: (_, _) {}),
      throwsFormatException,
    );
    expect(await dir.list().isEmpty, isTrue);

    final progress = <int>[];
    final path = await service.downloadApk(
      url,
      expectedSize: 3,
      onProgress: (received, total) {
        expect(total, 3);
        progress.add(received);
      },
    );
    expect(progress, [0, 1, 3]);
    expect(File(path).uri.pathSegments.last, 'RentaCarPH-update.apk');
    expect(await File(path).readAsBytes(), [1, 2, 3]);
  });

  group('APK cache', () {
    const url = 'https://github.com/example/mobile.apk';
    const update = AppUpdateInfo(
      version: '1.2.3',
      tagName: 'v1.2.3',
      title: '',
      notes: '',
      downloadUrl: url,
      sizeBytes: 3,
      publishedAt: null,
    );
    late Directory dir;
    late File metadata;
    late int requests;

    AppUpdateService createService() {
      final service = AppUpdateService(
        temporaryDirectory: () async => dir,
        createClient: () => MockClient((_) async {
          requests++;
          return http.Response.bytes([1, 2, 3], 200);
        }),
      );
      addTearDown(service.dispose);
      return service;
    }

    Future<String> download(AppUpdateService service) => service.downloadApk(
      url,
      expectedSize: update.sizeBytes,
      version: update.version,
      tagName: update.tagName,
      onProgress: (_, _) {},
    );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('rentacar-cache-');
      addTearDown(() => dir.delete(recursive: true));
      metadata = File('${dir.path}/RentaCarPH-update.meta.json');
      requests = 0;
    });

    test(
      'reuses the APK without HTTP requests across service instances',
      () async {
        final service = createService();
        final path = await download(service);
        final progress = <(int, int)>[];
        expect(jsonDecode(await metadata.readAsString()), {
          'downloadUrl': url,
          'sizeBytes': 3,
          'version': update.version,
          'tagName': update.tagName,
        });
        expect(await download(service), path);

        final reopened = createService();
        expect(await reopened.cachedApkPath(update), path);
        expect(
          await reopened.downloadApk(
            url,
            expectedSize: update.sizeBytes,
            version: update.version,
            tagName: update.tagName,
            onProgress: (received, total) => progress.add((received, total)),
          ),
          path,
        );
        expect(progress, [(3, 3)]);
        expect(requests, 1);
      },
    );

    for (final (field, value) in [
      ('downloadUrl', 'https://github.com/example/old.apk'),
      ('version', '1.2.2'),
      ('tagName', 'v1.2.3+1'),
      ('sizeBytes', 2),
    ]) {
      test('redownloads when cached $field differs', () async {
        final service = createService();
        final path = await download(service);
        final json = jsonDecode(await metadata.readAsString()) as Map;
        await metadata.writeAsString(jsonEncode(json..[field] = value));

        expect(await service.cachedApkPath(update), isNull);
        expect(await download(service), path);
        expect(await service.cachedApkPath(update), path);
        expect(requests, 2);
      });
    }

    test('redownloads when the APK on disk has been truncated', () async {
      final service = createService();
      final path = await download(service);
      await File(path).writeAsBytes([1]);

      expect(await service.cachedApkPath(update), isNull);
      expect(await download(service), path);
      expect(await File(path).readAsBytes(), [1, 2, 3]);
      expect(requests, 2);
    });

    test('redownloads when the sidecar is missing', () async {
      final service = createService();
      final path = await download(service);
      await metadata.delete();

      expect(await service.cachedApkPath(update), isNull);
      expect(await download(service), path);
      expect(await service.cachedApkPath(update), path);
      expect(requests, 2);
    });
  });
}
