import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/services/supabase_service.dart';

const _outputSize = 512;

Future<Attachment?> cropAvatarImage(BuildContext context, Attachment source) {
  return showModalBottomSheet<Attachment>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    enableDrag: false,
    showDragHandle: false,
    builder: (_) => _AvatarCropper(source),
  );
}

class AvatarCropGeometry {
  static const minZoom = 1.0;
  static const maxZoom = 3.0;

  final Size imageSize;
  final double zoom;
  final Rect sourceRect;

  AvatarCropGeometry.centered(Size imageSize)
    : this._(imageSize, minZoom, imageSize.center(Offset.zero));

  AvatarCropGeometry._(this.imageSize, this.zoom, Offset center)
    : sourceRect = _clampSquare(imageSize, zoom, center);

  static Rect _clampSquare(Size imageSize, double zoom, Offset center) {
    final side = imageSize.shortestSide / zoom;
    return Rect.fromLTWH(
      (center.dx - side / 2).clamp(0.0, imageSize.width - side),
      (center.dy - side / 2).clamp(0.0, imageSize.height - side),
      side,
      side,
    );
  }

  // Focal points are relative to the frame center, in units of its side length.
  AvatarCropGeometry transform({
    required double zoom,
    Offset previousFocal = Offset.zero,
    Offset focal = Offset.zero,
  }) {
    final nextZoom = zoom.clamp(minZoom, maxZoom);
    final nextSide = imageSize.shortestSide / nextZoom;
    final imageFocal = sourceRect.center + previousFocal * sourceRect.width;
    return AvatarCropGeometry._(
      imageSize,
      nextZoom,
      imageFocal - focal * nextSide,
    );
  }
}

class _AvatarCropper extends StatefulWidget {
  const _AvatarCropper(this.source);

  final Attachment source;

  @override
  State<_AvatarCropper> createState() => _AvatarCropperState();
}

class _AvatarCropperState extends State<_AvatarCropper> {
  ui.Image? _image;
  AvatarCropGeometry? _crop;
  bool _saving = false;
  String? _error;
  double _gestureZoom = AvatarCropGeometry.minZoom;
  Offset _previousFocal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.source.bytes);
      try {
        final frame = await codec.getNextFrame();
        final image = frame.image;
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() {
          _image = image;
          _crop = AvatarCropGeometry.centered(
            Size(image.width.toDouble(), image.height.toDouble()),
          );
        });
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open this photo.');
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const output = Rect.fromLTWH(0, 0, _outputSize * 1.0, _outputSize * 1.0);
      _drawCrop(canvas, _image!, _crop!.sourceRect, output);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(_outputSize, _outputSize);
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw StateError('Failed to encode cropped photo.');
          final attachment = Attachment.fromBytes(
            name: 'avatar-512x512.png',
            mime: 'image/png',
            bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
          if (mounted && ModalRoute.of(context)?.isCurrent == true) {
            Navigator.pop(context, attachment);
          }
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the crop. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final crop = _crop;
    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = math.min(
              280.0,
              math.min(constraints.maxWidth, constraints.maxHeight * 0.5),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Crop Profile Photo', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                if (crop != null)
                  SizedBox.square(
                    dimension: side,
                    child: GestureDetector(
                      onScaleStart: _saving
                          ? null
                          : (details) {
                              _gestureZoom = crop.zoom;
                              _previousFocal = _relativeFocal(
                                details.localFocalPoint,
                                side,
                              );
                            },
                      onScaleUpdate: _saving
                          ? null
                          : (details) {
                              final focal = _relativeFocal(
                                details.localFocalPoint,
                                side,
                              );
                              setState(() {
                                _crop = _crop!.transform(
                                  zoom: _gestureZoom * details.scale,
                                  previousFocal: _previousFocal,
                                  focal: focal,
                                );
                                _previousFocal = focal;
                              });
                            },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CustomPaint(
                          painter: _CropPreview(_image!, crop.sourceRect),
                        ),
                      ),
                    ),
                  )
                else if (_error == null)
                  SizedBox.square(
                    dimension: side,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (crop != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Drag to reposition · Pinch or slide to zoom · Saved at 512 × 512 px (1:1)',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                          Row(
                            children: [
                              Text('Zoom ${crop.zoom.toStringAsFixed(1)}x'),
                              Expanded(
                                child: Slider(
                                  value: crop.zoom,
                                  min: AvatarCropGeometry.minZoom,
                                  max: AvatarCropGeometry.maxZoom,
                                  semanticFormatterCallback: (value) =>
                                      'Zoom ${value.toStringAsFixed(1)}x',
                                  onChanged: _saving
                                      ? null
                                      : (value) => setState(() {
                                          _crop = _crop!.transform(zoom: value);
                                        }),
                                ),
                              ),
                              TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => setState(() {
                                        _crop = AvatarCropGeometry.centered(
                                          crop.imageSize,
                                        );
                                      }),
                                child: const Text('Reset'),
                              ),
                            ],
                          ),
                        ],
                        if (_error case final error?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              error,
                              style: TextStyle(color: theme.colorScheme.error),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        if (crop != null)
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            child: Text(_saving ? 'Saving…' : 'Use photo'),
                          ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Offset _relativeFocal(Offset point, double side) =>
    point / side - const Offset(0.5, 0.5);

void _drawCrop(Canvas canvas, ui.Image image, Rect source, Rect destination) {
  canvas.drawImageRect(
    image,
    source,
    destination,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

class _CropPreview extends CustomPainter {
  const _CropPreview(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    _drawCrop(canvas, image, source, frame);
    final circle = Rect.fromCircle(
      center: frame.center,
      radius: size.shortestSide / 2 - 1,
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(frame)
        ..addOval(circle),
      Paint()..color = Colors.black38,
    );
    canvas.drawOval(
      circle,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_CropPreview oldDelegate) =>
      image != oldDelegate.image || source != oldDelegate.source;
}
