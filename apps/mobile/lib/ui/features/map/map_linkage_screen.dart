import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../../data/services/google_maps_service.dart';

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
  final ValueChanged<GoogleMapController>? onMapCreated;
  final LatLng? place;
  final bool liteMode;
  const PickupMap(
    this.vehicles, {
    super.key,
    this.selected,
    this.onSelect,
    this.onMapCreated,
    this.place,
    this.liteMode = false,
  });

  double _hue(Vehicle v) => selected?.id == v.id
      ? BitmapDescriptor.hueRed
      : switch (v.status) {
          'available' => BitmapDescriptor.hueGreen,
          'on_rental' => BitmapDescriptor.hueAzure,
          _ => BitmapDescriptor.hueOrange,
        };

  @override
  Widget build(BuildContext context) => GoogleMap(
    initialCameraPosition: CameraPosition(
      target: liteMode && selected != null
          ? LatLng(selected!.lat, selected!.lng)
          : cebu,
      zoom: liteMode ? 15 : 12,
    ),
    onMapCreated: onMapCreated,
    liteModeEnabled: liteMode,
    zoomControlsEnabled: false,
    myLocationButtonEnabled: false,
    mapToolbarEnabled: false,
    scrollGesturesEnabled: !liteMode,
    zoomGesturesEnabled: !liteMode,
    markers: {
      for (final v in vehicles)
        Marker(
          markerId: MarkerId(v.id),
          position: LatLng(v.lat, v.lng),
          consumeTapEvents: onSelect != null,
          onTap: () => onSelect?.call(v),
          icon: BitmapDescriptor.defaultMarkerWithHue(_hue(v)),
        ),
      if (place != null)
        Marker(
          markerId: const MarkerId('address-search'),
          position: place!,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
        ),
    },
  );
}

class MapLinkageScreen extends StatefulWidget {
  const MapLinkageScreen({super.key});
  @override
  State<MapLinkageScreen> createState() => _MapLinkageScreenState();
}

class _MapLinkageScreenState extends State<MapLinkageScreen> {
  final geocoder = GoogleMapsService();
  GoogleMapController? controller;
  CameraUpdate? pendingCamera;
  String query = '';
  String? selectedId;
  LatLng? place;
  bool searching = false;

  void move(LatLng point, double zoom) {
    final update = CameraUpdate.newLatLngZoom(point, zoom);
    if (controller == null) {
      pendingCamera = update;
    } else {
      controller!.animateCamera(update);
    }
  }

  void select(Vehicle v) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      selectedId = v.id;
      place = null;
    });
    move(LatLng(v.lat, v.lng), 15);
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
      move(point, 14);
    } catch (e) {
      if (mounted && query == text) notice(context, friendly(e));
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<VehicleRepository>();
    return HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'Google Map Linkage',
        back: true,
        compact: true,
      ),
      body: StreamBuilder<List<Vehicle>>(
        stream: repo.watchFleet(),
        initialData:
            repo.cache.peekStream<List<Vehicle>>('fleet:live') ??
            repo.cache.peek<List<Vehicle>>('fleet'),
        builder: (_, snapshot) {
          final cars = snapshot.data ?? const <Vehicle>[];
          final matches = cars
              .where(
                (v) => '${v.plate} ${v.title} ${v.address}'
                    .toLowerCase()
                    .contains(query.trim().toLowerCase()),
              )
              .toList();
          final selected = matches.where((v) => v.id == selectedId).firstOrNull;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Panel(
                        color: crimson,
                        child: Text(
                          'Google Map Linkage: Track and monitor vehicles in real-time',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionTitle('Fleet Location'),
                            const SizedBox(height: 6),
                            TextField(
                              textInputAction: TextInputAction.search,
                              onChanged: (value) => setState(() {
                                query = value;
                                selectedId = null;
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
                            const SizedBox(height: 8),
                            _fleetChips(snapshot, matches, repo),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverLayoutBuilder(
                builder: (_, constraints) => SliverToBoxAdapter(
                  child: SizedBox(
                    height: math.max(
                      280,
                      constraints.viewportMainAxisExtent -
                          constraints.precedingScrollExtent,
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: PickupMap(
                            place == null ? matches : cars,
                            selected: selected,
                            place: place,
                            onSelect: select,
                            onMapCreated: (map) {
                              controller = map;
                              if (pendingCamera != null) {
                                map.moveCamera(pendingCamera!);
                              }
                              pendingCamera = null;
                            },
                          ),
                        ),
                        if (selected != null)
                          Positioned(
                            left: 14,
                            right: 14,
                            bottom: 32,
                            child: _pinCard(selected),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pinCard(Vehicle selected) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(
              width: 60,
              child: VehiclePhoto(selected.images.firstOrNull, height: 40),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${selected.plate} · ${selected.title}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => setState(() => selectedId = null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        Text(
          'Current Location: ${selected.address}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(selected.status),
        ),
        FilledButton.icon(
          onPressed: () => directions(context, selected),
          icon: const Icon(Icons.directions),
          label: const Text('Get Directions'),
        ),
      ],
    ),
  );

  Widget _fleetChips(
    AsyncSnapshot<List<Vehicle>> snapshot,
    List<Vehicle> matches,
    VehicleRepository repo,
  ) {
    if (snapshot.hasError && !snapshot.hasData) {
      return TextButton(
        onPressed: () => repo.cache.invalidate('fleet:live'),
        child: const Text('Fleet unavailable. Try again'),
      );
    }
    if (snapshot.hasData && matches.isEmpty) {
      return SizedBox(
        height: 52,
        child: Center(
          child: Text(
            query.isEmpty
                ? 'No vehicles to display.'
                : 'Search this Cebu address to place a pin.',
          ),
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: snapshot.hasData ? matches.length : 3,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (!snapshot.hasData) return const MapChipSkeleton();
          final car = matches[i];
          return OutlinedButton.icon(
            onPressed: () => select(car),
            style: OutlinedButton.styleFrom(
              backgroundColor: car.id == selectedId ? roseTint : Colors.white,
            ),
            icon: const Icon(Icons.directions_car_outlined),
            label: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${car.plate} · ${car.title}'),
                StatusPill(car.status),
              ],
            ),
          );
        },
      ),
    );
  }
}
