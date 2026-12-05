import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class AppUpdateInfo {
  final String version, tagName, title, notes, downloadUrl;
  final int sizeBytes;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.version,
    required this.tagName,
    required this.title,
    required this.notes,
    required this.downloadUrl,
    required this.sizeBytes,
    required this.publishedAt,
  });
}

class AppUpdateCheckResult {
  final String currentVersion;
  final AppUpdateInfo? latest;
  bool get hasUpdate =>
      latest != null &&
      AppUpdateService.isNewerVersion(latest!.version, currentVersion);

  const AppUpdateCheckResult(this.currentVersion, this.latest);
}

class AppUpdateService {
  static const latestReleaseApi =
      'https://api.github.com/repos/danrave1234/RentaCarPH/releases/latest';
  static const _channel = MethodChannel(
    'ph.rentacar.rentacarph_mobile/updater',
  );
  static const _timeout = Duration(seconds: 30);
  static final _tagPattern = RegExp(r'^[vV]?(\d+\.\d+\.\d+)(?:\+[\w.-]+)?$');

  final http.Client Function() _createClient;
  final Future<Directory> Function() _temporaryDirectory;
  final latestResult = ValueNotifier<AppUpdateCheckResult?>(null);
  bool _disposed = false;
  DateTime? _expires;
  Future<AppUpdateCheckResult>? _checking;
  bool _downloading = false;

  AppUpdateService({
    http.Client Function()? createClient,
    Future<Directory> Function()? temporaryDirectory,
  }) : _createClient = createClient ?? http.Client.new,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String? _version(String tag) =>
      _tagPattern.firstMatch(tag.trim())?.group(1);

  static bool isNewerVersion(String remoteTag, String currentVersion) {
    final remote = _version(remoteTag)?.split('.');
    final current = _version(currentVersion)?.split('.');
    if (remote == null || current == null) return false;
    for (var i = 0; i < remote.length; i++) {
      final order = BigInt.parse(remote[i]).compareTo(BigInt.parse(current[i]));
      if (order != 0) return order > 0;
    }
    return false;
  }

  Future<String> currentVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  Future<AppUpdateCheckResult> checkForUpdate({bool force = false}) {
    final pending = _checking;
    if (pending != null) return pending;
    final cached = latestResult.value;
    if (!force && cached != null && _expires?.isAfter(DateTime.now()) == true) {
      return Future.value(cached);
    }
    return _checking = _fetchLatest().whenComplete(() => _checking = null);
  }

  Future<AppUpdateCheckResult> _fetchLatest() async {
    final client = _createClient();
    try {
      final response = await client
          .get(
            Uri.parse(latestReleaseApi),
            headers: {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'RentaCarPH-Android',
            },
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw const FormatException(
          'Could not check GitHub for updates. Try again later.',
        );
      }
      final release =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final installed = await currentVersion();
      final result = AppUpdateCheckResult(
        installed,
        _parseRelease(release, installed),
      );
      _expires = DateTime.now().add(const Duration(minutes: 15));
      if (!_disposed) latestResult.value = result;
      return result;
    } finally {
      client.close();
    }
  }

  static AppUpdateInfo? _parseRelease(
    Map<String, dynamic> release,
    String installed,
  ) {
    final tag = release['tag_name'] as String;
    final version = _version(tag);
    if (version == null) {
      throw const FormatException('Unrecognized release version.');
    }
    final assets = (release['assets'] as List)
        .whereType<Map<String, dynamic>>();
    final apks = assets.where(
      (asset) => (asset['name'] as String).toLowerCase().endsWith('.apk'),
    );
    if (apks.isEmpty) {
      if (!isNewerVersion(version, installed)) return null;
      throw const FormatException('This release has no Android APK yet.');
    }
    final apk = apks.firstWhere(
      (asset) => asset['name'] == 'RentaCarPH-android.apk',
      orElse: () => apks.first,
    );
    final url = apk['browser_download_url'] as String;
    _releaseUri(Uri.parse(url));
    return AppUpdateInfo(
      version: version,
      tagName: tag,
      title: release['name'] as String? ?? tag,
      notes: release['body'] as String? ?? '',
      downloadUrl: url,
      sizeBytes: apk['size'] as int? ?? 0,
      publishedAt: DateTime.tryParse(release['published_at'] as String? ?? ''),
    );
  }

  static Uri _releaseUri(Uri uri) {
    const hosts = {
      'github.com',
      'objects.githubusercontent.com',
      'release-assets.githubusercontent.com',
    };
    if (uri.scheme != 'https' ||
        !hosts.contains(uri.host) ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException('The update download link is invalid.');
    }
    return uri;
  }

  static Future<http.StreamedResponse> _requestApk(
    http.Client client,
    String url,
  ) async {
    var uri = _releaseUri(Uri.parse(url));
    for (var redirects = 0; ; redirects++) {
      final request = http.Request('GET', uri)..followRedirects = false;
      final response = await client.send(request).timeout(_timeout);
      if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        return response;
      }
      await response.stream.listen(null).cancel();
      final location = response.headers['location'];
      if (redirects >= 5 || location == null || location.isEmpty) {
        throw const FormatException('The update download redirect is invalid.');
      }
      uri = _releaseUri(uri.resolve(location));
    }
  }

  Future<String> downloadApk(
    String url, {
    required void Function(int received, int total) onProgress,
    int expectedSize = 0,
  }) async {
    if (_downloading) throw StateError('An update is already downloading.');
    final client = _createClient();
    _downloading = true;
    File? partial;
    try {
      final response = await _requestApk(client, url);
      if (response.statusCode != 200) {
        throw const FormatException(
          'Could not download the APK. Please try again.',
        );
      }
      final length = response.contentLength;
      final total = length ?? expectedSize;
      final directory = await _temporaryDirectory();
      final path = '${directory.path}/RentaCarPH-update.apk';
      partial = File('$path.part');
      final sink = partial.openWrite();
      var received = 0;
      try {
        onProgress(0, total);
        await sink.addStream(
          response.stream.timeout(_timeout).map((chunk) {
            received += chunk.length;
            onProgress(received, total);
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      if (received == 0 ||
          (length != null && received != length) ||
          (expectedSize > 0 && received != expectedSize)) {
        throw const FormatException(
          'The APK download was incomplete. Please retry.',
        );
      }
      return (await partial.rename(path)).path;
    } finally {
      client.close();
      try {
        if (partial != null && await partial.exists()) await partial.delete();
      } finally {
        _downloading = false;
      }
    }
  }

  Future<void> installApk(String filePath) =>
      _channel.invokeMethod<void>('installApk', {'path': filePath});

  void dispose() {
    _disposed = true;
    latestResult.dispose();
  }
}
