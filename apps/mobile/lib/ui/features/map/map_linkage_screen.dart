import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../../data/services/nominatim_service.dart';

const cebu = LatLng(10.3157, 123.8854);
Future<void> directions(BuildContext context, Vehicle v) async {
  final app = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => Padding(
      padding: inset,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Get Directions'),
          Text(v.address),
          gap,
          for (final name in ['Google Maps', 'Waze'])
            ListTile(
              leading: Icon(
                name == 'Waze' ? Icons.navigation_outlined : Icons.map_outlined,
                color: red,
              ),
              title: Text(name),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => Navigator.pop(sheet, name),
            ),
        ],
      ),
    ),
  );
  if (app == null) return;
  final coords = '${v.lat},${v.lng}';
  final uri = app == 'Waze'
      ? Uri.https('waze.com', '/ul', {'ll': coords, 'navigate': 'yes'})
      : Uri.https('www.google.com', '/maps/dir/', {
          'api': '1',
          'destination': coords,
        });
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception();
    }
  } catch (_) {
    if (context.mounted) {
      notice(context, 'Could not open $app. Pickup is at ${v.address}.');
    }
  }
}

class PickupMap extends StatelessWidget {
  final List<Vehicle> vehicles;
  final Vehicle? selected;
  final ValueChanged<Vehicle>? onSelect;
  final MapController? controller;
  final LatLng? place;
  const PickupMap(
    this.vehicles, {
    super.key,
    this.selected,
    this.onSelect,
    this.controller,
    this.place,
  });
  @override
  Widget build(BuildContext context) => FlutterMap(
    mapController: controller,
    options: MapOptions(
      initialCenter: onSelect == null && selected != null
          ? LatLng(selected!.lat, selected!.lng)
          : cebu,
      initialZoom: onSelect == null ? 15 : 12,
      interactionOptions: InteractionOptions(
        flags: onSelect == null ? InteractiveFlag.none : InteractiveFlag.all,
      ),
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'ph.rentacar.rentacarph_mobile',
        maxNativeZoom: 19,
      ),
      MarkerLayer(
        markers: [
          for (final v in vehicles)
            Marker(
              point: LatLng(v.lat, v.lng),
              height: 46,
              width: 46,
              child: IconButton(
                tooltip: '${v.plate} · ${v.title}',
                onPressed: onSelect == null ? null : () => onSelect!(v),
                icon: Icon(
                  Icons.location_pin,
                  size: selected?.id == v.id ? 38 : 30,
                  color: v.status == 'on_rental' ? Colors.blue : crimson,
                ),
              ),
            ),
          if (place != null)
            Marker(
              point: place!,
              child: const Icon(Icons.my_location, color: Colors.indigo),
            ),
        ],
      ),
      Align(
        alignment: Alignment.bottomRight,
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class MapLinkageScreen extends StatefulWidget {
  const MapLinkageScreen({super.key});
  @override
  State<MapLinkageScreen> createState() => _MapLinkageScreenState();
}

class _MapLinkageScreenState extends State<MapLinkageScreen> {
  final controller = MapController(), geocoder = NominatimService();
  late Future<List<Vehicle>> fleet;
  String query = '';
  Vehicle? selected;
  LatLng? place;
  bool searching = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    fleet = context.read<VehicleRepository>().fleet();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void select(Vehicle v) {
    setState(() => selected = v);
    controller.move(LatLng(v.lat, v.lng), 15);
  }

  Future<void> searchPlace(List<Vehicle> matches) async {
    if (query.trim().isEmpty || searching) return;
    if (matches.isNotEmpty) {
      select(matches.first);
      return;
    }
    final text = query;
    setState(() => searching = true);
    try {
      final point = await geocoder.locate(text);
      if (!mounted || query != text) return;
      if (point == null) {
        notice(context, 'No Cebu address found.');
        return;
      }
      setState(() => place = point);
      controller.move(point, 14);
    } catch (e) {
      if (mounted) notice(context, friendly(e));
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Map Linkage')),
    body: FutureBuilder(
      future: fleet,
      builder: (_, s) => AsyncContent(s, (cars) {
        final matches = cars
            .where(
              (v) => '${v.plate} ${v.title} ${v.address}'
                  .toLowerCase()
                  .contains(query.trim().toLowerCase()),
            )
            .toList();
        final v = selected;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: red,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: const Text(
                'Track and locate available vehicles & pickup points in Cebu City',
                style: TextStyle(color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Fleet Location'),
                  const SizedBox(height: 5),
                  TextField(
                    textInputAction: TextInputAction.search,
                    onChanged: (s) => setState(() {
                      query = s;
                      selected = null;
                      place = null;
                    }),
                    onSubmitted: (_) => searchPlace(matches),
                    decoration: InputDecoration(
                      hintText: 'Search vehicle (plate no., model, or Cebu address)...',
                      suffixIcon: IconButton(
                        tooltip: 'Find location',
                        onPressed: searching
                            ? null
                            : () => searchPlace(matches),
                        icon: const Icon(Icons.search),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 64,
              child: matches.isEmpty
                  ? Center(
                      child: Text(
                        query.isEmpty
                            ? 'No vehicles to display.'
                            : 'Search this Cebu address to place a pin.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final car = matches[i];
                        return OutlinedButton.icon(
                          onPressed: () => select(car),
                          icon: const Icon(Icons.pin_drop_outlined),
                          label: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${car.plate} • ${car.title}'),
                              StatusPill(car.status),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PickupMap(
                      query.isEmpty || place != null ? cars : matches,
                      selected: v,
                      onSelect: select,
                      controller: controller,
                      place: place,
                    ),
                  ),
                  if (v != null)
                    Positioned(
                      bottom: 34,
                      left: 12,
                      right: 12,
                      child: Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 64,
                                  child: VehiclePhoto(
                                    v.images.firstOrNull,
                                    height: 48,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${v.plate} • ${v.title}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Close',
                                  onPressed: () =>
                                      setState(() => selected = null),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            Text('Current Location · ${v.address}'),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: StatusPill(v.status),
                            ),
                            FilledButton.icon(
                              onPressed: () => directions(context, v),
                              icon: const Icon(Icons.directions),
                              label: const Text('Get Directions'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      }, retry: () => setState(load)),
    ),
  );
}
