import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/app_update_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

Future<void>? _openSheet;

Future<void> showAppUpdateSheet(
  BuildContext context,
  AppUpdateInfo update,
  String currentVersion,
) {
  final service = context.read<AppUpdateService>();
  return _openSheet ??= showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.white,
    builder: (_) => _UpdateSheet(update, currentVersion, service),
  ).whenComplete(() => _openSheet = null);
}

class _UpdateSheet extends StatefulWidget {
  final AppUpdateInfo update;
  final String currentVersion;
  final AppUpdateService service;
  const _UpdateSheet(this.update, this.currentVersion, this.service);

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  int received = 0;
  late int total = widget.update.sizeBytes;
  bool busy = false;
  String? error, path;

  @override
  void initState() {
    super.initState();
    _loadCachedApk();
  }

  Future<void> _loadCachedApk() async {
    final cachedPath = await widget.service.cachedApkPath(widget.update);
    if (cachedPath == null || !mounted || busy || path != null) return;
    final expectedSize = widget.update.sizeBytes;
    final int bytes;
    try {
      bytes = expectedSize > 0 ? expectedSize : await File(cachedPath).length();
    } on FileSystemException {
      return;
    }
    if (!mounted || busy || path != null || bytes <= 0) return;
    setState(() {
      path = cachedPath;
      received = total = bytes;
    });
  }

  String mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Future<void> downloadAndInstall() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      path ??= await widget.service.downloadApk(
        widget.update.downloadUrl,
        expectedSize: widget.update.sizeBytes,
        version: widget.update.version,
        tagName: widget.update.tagName,
        onProgress: (bytes, length) {
          if (!mounted) return;
          setState(() {
            received = bytes;
            total = length;
          });
        },
      );
      if (!mounted) return;
      await widget.service.installApk(path!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = path == null
            ? (e is FormatException
                  ? e.message
                  : 'Download interrupted. Check your connection and try again.')
            : 'Could not open the Android installer. Try again or download the APK in your browser.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openBrowser() async {
    try {
      if (await launchUrl(
        Uri.parse(widget.update.downloadUrl),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // A browser may be unavailable on this device.
    }
    if (mounted) {
      setState(() => error = 'Could not open a browser on this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
    return PopScope(
      canPop: !busy,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Update Available'),
              const SizedBox(height: 6),
              Text(
                [
                  'v${widget.currentVersion} → ${update.tagName}',
                  if (update.sizeBytes > 0) mb(update.sizeBytes),
                ].join('  ·  '),
                style: const TextStyle(
                  color: crimson,
                  fontWeight: FontWeight.w700,
                ),
              ),
              gap,
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (update.title.isNotEmpty &&
                          update.title != update.tagName)
                        Text(
                          update.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      Text(
                        update.notes.trim().isEmpty
                            ? 'No release notes provided.'
                            : update.notes.trim(),
                      ),
                    ],
                  ),
                ),
              ),
              gap,
              if (busy) ...[
                LinearProgressIndicator(value: progress, color: crimson),
                const SizedBox(height: 8),
                Text(
                  progress == null
                      ? mb(received)
                      : '${(progress * 100).floor()}%  ·  ${mb(received)} / ${mb(total)}',
                ),
              ] else ...[
                if (path != null) ...[
                  Text(
                    'Downloaded · Ready to install',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: red)),
                  TextButton(
                    onPressed: openBrowser,
                    child: const Text('Open in Browser'),
                  ),
                ],
                FilledButton.icon(
                  onPressed: downloadAndInstall,
                  icon: const Icon(TablerIcons.download),
                  label: Text(
                    path == null
                        ? (error == null ? 'Download & Install' : 'Retry')
                        : (error == null ? 'Install Update' : 'Retry Install'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Later'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
