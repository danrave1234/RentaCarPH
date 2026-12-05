import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentacarph_mobile/core/widgets/vehicle_card.dart';

void main() {
  testWidgets(
    'VehiclePhoto contains the whole image and accepts thumbnail sizing',
    (tester) async {
      const url = 'https://example.test/car.jpg';
      for (final photo in [
        const VehiclePhoto(url),
        const VehiclePhoto(url, height: 40, fit: BoxFit.cover),
      ]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: SizedBox(width: 200, child: photo)),
          ),
        );
        final image = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        final thumbnail = photo.height == 40;
        expect(image.fit, thumbnail ? BoxFit.cover : BoxFit.contain);
        expect(
          tester.getSize(find.byType(VehiclePhoto)).height,
          thumbnail ? 40 : 180,
        );
      }
    },
  );
}
