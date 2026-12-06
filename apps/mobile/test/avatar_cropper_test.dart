import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/core/widgets/avatar_cropper.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';

void main() {
  test('crop stays square and inside landscape and portrait images', () {
    for (final size in [const Size(900, 600), const Size(600, 900)]) {
      final centered = AvatarCropGeometry.centered(size);
      expect(centered.sourceRect.center, size.center(Offset.zero));
      expect(centered.sourceRect.size, const Size.square(600));

      final topLeft = centered.transform(zoom: 10, focal: const Offset(4, 4));
      expect(topLeft.zoom, 3);
      expect(topLeft.sourceRect, const Rect.fromLTWH(0, 0, 200, 200));

      final bottomRight = topLeft.transform(
        zoom: 3,
        focal: const Offset(-4, -4),
      );
      expect(
        bottomRight.sourceRect.bottomRight,
        Offset(size.width, size.height),
      );
      expect(bottomRight.sourceRect.size, const Size.square(200));

      final zoomedOut = bottomRight.transform(zoom: 0.5);
      expect(zoomedOut.zoom, 1);
      expect(zoomedOut.sourceRect.size, const Size.square(600));
      expect(zoomedOut.sourceRect.left, greaterThanOrEqualTo(0));
      expect(zoomedOut.sourceRect.top, greaterThanOrEqualTo(0));
      expect(zoomedOut.sourceRect.right, lessThanOrEqualTo(size.width));
      expect(zoomedOut.sourceRect.bottom, lessThanOrEqualTo(size.height));
    }
  });

  test(
    'zoom and pan keep the same image point under the pinch focal point',
    () {
      final initial = AvatarCropGeometry.centered(const Size(900, 600));
      const start = Offset(0.25, -0.25);
      const end = Offset(0.125, -0.125);
      final next = initial.transform(zoom: 2, previousFocal: start, focal: end);
      expect(
        next.sourceRect.center + end * next.sourceRect.width,
        initial.sourceRect.center + start * initial.sourceRect.width,
      );
    },
  );

  testWidgets('crop sheet pinches, resets, pans and exports a 512px PNG', (
    tester,
  ) async {
    final source = await tester.runAsync(_makeSource);
    Attachment? cropped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  cropped = await cropAvatarImage(context, source!),
              child: const Text('Open cropper'),
            ),
          ),
        ),
      ),
    );

    final slider = find.byType(Slider);
    await tester.runAsync(() async {
      await tester.tap(find.text('Open cropper'));
      await _pumpUntil(tester, () => slider.evaluate().isNotEmpty);
    });
    await tester.pumpAndSettle();
    expect(find.text('Crop Profile Photo'), findsOneWidget);
    expect(tester.widget<Slider>(slider).value, 1);

    final frame = find.byWidgetPredicate(
      (widget) => widget is GestureDetector && widget.onScaleUpdate != null,
    );
    expect(tester.getSize(frame), const Size.square(280));
    final center = tester.getCenter(frame);
    final left = await tester.startGesture(center - const Offset(35, 0));
    final right = await tester.startGesture(center + const Offset(35, 0));
    await left.moveBy(const Offset(-25, 0));
    await right.moveBy(const Offset(25, 0));
    await left.moveBy(const Offset(-25, 0));
    await right.moveBy(const Offset(25, 0));
    await left.up();
    await right.up();
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, greaterThan(1));

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, 1);
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-24, 16));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, greaterThan(2.5));

    final drag = await tester.startGesture(center + const Offset(100, 0));
    await drag.moveBy(const Offset(-80, 0));
    await drag.moveBy(const Offset(-150, 0));
    await drag.up();
    await tester.pump();

    final decoded = await tester.runAsync(() async {
      await tester.tap(find.text('Use photo'));
      await _pumpUntil(tester, () => cropped != null);
      final codec = await ui.instantiateImageCodec(cropped!.bytes);
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    });
    await tester.pumpAndSettle();

    expect(cropped!.name, 'avatar-512x512.png');
    expect(cropped!.mime, 'image/png');
    expect(cropped!.bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(decoded!.width, 512);
    expect(decoded.height, 512);
    try {
      final rgba = await tester.runAsync(() => decoded.toByteData());
      final bytes = rgba!.buffer.asUint8List(
        rgba.offsetInBytes,
        rgba.lengthInBytes,
      );
      // Dragging left frames the blue half, including the corners under the guide.
      for (final pixel in [0, 511, 512 * 256 + 256, 512 * 512 - 1]) {
        expect(bytes.sublist(pixel * 4, pixel * 4 + 4), [0, 0, 255, 255]);
      }
    } finally {
      decoded.dispose();
    }
  });
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  final elapsed = Stopwatch()..start();
  while (!condition() && elapsed.elapsed < const Duration(seconds: 5)) {
    await tester.pump(const Duration(milliseconds: 16));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue);
}

Future<Attachment> _makeSource() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, 300, 400),
      Paint()..color = const Color(0xffff0000),
    )
    ..drawRect(
      const Rect.fromLTWH(300, 0, 300, 400),
      Paint()..color = const Color(0xff0000ff),
    );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(600, 400);
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return Attachment.fromBytes(
      name: 'photo.png',
      mime: 'image/png',
      bytes: Uint8List.sublistView(png),
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}
