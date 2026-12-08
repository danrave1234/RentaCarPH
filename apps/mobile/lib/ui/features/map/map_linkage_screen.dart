import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../../data/services/google_maps_service.dart';

const cebu = LatLng(10.3157, 123.8854);
Future<void> directions(
  BuildContext context,
  Vehicle v, {
  String? address,
}) async {
  final destination = address ?? v.address;
  final app = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      top: false,
      child: Padding(
        padding: inset,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('Get Directions'),
            Text(destination),
            gap,
            for (final name in ['Google Maps', 'Waze'])
              ListTile(
                leading: Icon(
                  name == 'Waze' ? TablerIcons.navigation : TablerIcons.map,
                  color: red,
                ),
                title: Text(name),
                trailing: const Icon(TablerIcons.external_link),
                onTap: () => Navigator.pop(sheet, name),
              ),
          ],
        ),
      ),
    ),
  );
  if (app == null) return;
  final coords = '${v.lat},${v.lng}';
  final uri = app == 'Waze'
      ? Uri.https('waze.com', '/ul', {
          if (address == null) 'll': coords else 'q': address,
          'navigate': 'yes',
        })
      : Uri.https('www.google.com', '/maps/dir/', {
          'api': '1',
          'destination': address ?? coords,
        });
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception();
    }
  } catch (_) {
    if (context.mounted) {
      notice(context, 'Could not open $app. Destination is $destination.');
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

  static final _vehiclePins = {
    for (final name in ['selected', 'available', 'on-rental', 'other'])
      name: AssetMapBitmap('assets/images/map-vehicle-$name.png', width: 36),
  };

  BitmapDescriptor _vehiclePin(Vehicle vehicle) =>
      _vehiclePins[selected?.id == vehicle.id
          ? 'selected'
          : switch (vehicle.status) {
              'available' => 'available',
              'on_rental' => 'on-rental',
              _ => 'other',
            }]!;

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
    gestureRecognizers: liteMode
        ? const <Factory<OneSequenceGestureRecognizer>>{}
        : <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
          },
    zoomControlsEnabled: !liteMode,
    myLocationButtonEnabled: false,
    mapToolbarEnabled: false,
    scrollGesturesEnabled: !liteMode,
    zoomGesturesEnabled: !liteMode,
    rotateGesturesEnabled: !liteMode,
    tiltGesturesEnabled: !liteMode,
    markers: {
      for (final v in vehicles)
        Marker(
          markerId: MarkerId(v.id),
          position: LatLng(v.lat, v.lng),
          consumeTapEvents: onSelect != null,
          onTap: () => onSelect?.call(v),
          icon: _vehiclePin(v),
          zIndexInt: selected?.id == v.id ? 1 : 0,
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
  final GoogleMapsService? geocoder;
  const MapLinkageScreen({super.key, this.geocoder});
  @override
  State<MapLinkageScreen> createState() => _MapLinkageScreenState();
}

class _MapLinkageScreenState extends State<MapLinkageScreen> {
  late final geocoder = widget.geocoder ?? GoogleMapsService();
  GoogleMapController? controller;
  CameraUpdate? pendingCamera;
  String query = '';
  String? selectedId;
  LatLng? place;
  bool searching = false;
  Stream<List<Booking>>? renterBookings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    renterBookings = context.watch<BookingRepository?>()?.watchBookings();
  }

  void _onMapCreated(GoogleMapController map) {
    if (!mounted) return;
    setState(() => controller = map);
    if (pendingCamera != null) map.moveCamera(pendingCamera!);
    pendingCamera = null;
  }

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
    setState(() => selectedId = v.id);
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
      maxBodyWidth: double.infinity,
      header: const CurvedCrimsonHeader(
        'Google Map Linkage',
        back: true,
        compact: true,
        actions: MainHeaderActions(),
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
          final displayed = place == null ? matches : cars;
          final selected = displayed
              .where((v) => v.id == selectedId)
              .firstOrNull;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(TablerIcons.car, size: 20, color: crimson),
                        SizedBox(width: 8),
                        SectionTitle('Fleet locations'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      textInputAction: TextInputAction.search,
                      onChanged: (value) => setState(() {
                        query = value;
                        selectedId = null;
                        place = null;
                      }),
                      onSubmitted: (_) => searchPlace(matches),
                      decoration: InputDecoration(
                        hintText: 'Plate, model, or address',
                        prefixIcon: const Icon(TablerIcons.search),
                        suffixIcon: IconButton(
                          tooltip: 'Find location',
                          onPressed: searching
                              ? null
                              : () => searchPlace(matches),
                          icon: const Icon(TablerIcons.map_pin),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _fleetChips(snapshot, displayed, repo),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PickupMap(
                        displayed,
                        selected: selected,
                        place: place,
                        onSelect: select,
                        onMapCreated: _onMapCreated,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: IgnorePointer(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: controller == null
                              ? const LinearProgressIndicator(
                                  minHeight: 2,
                                  semanticsLabel: 'Loading map',
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    if (selected != null)
                      Positioned(
                        left: 14,
                        right: 14,
                        top: 8,
                        bottom: 32,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 540),
                            child: SingleChildScrollView(
                              child: StreamBuilder<List<Booking>>(
                                stream: renterBookings,
                                builder: (_, snapshot) => _pinCard(
                                  selected,
                                  snapshot.data
                                      ?.where(
                                        (booking) =>
                                            booking.vehicleId == selected.id &&
                                            booking.status == 'ongoing',
                                      )
                                      .firstOrNull,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pinCard(Vehicle selected, Booking? rental) => Panel(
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
              icon: const Icon(TablerIcons.x),
            ),
          ],
        ),
        _LocationDetail(
          icon: TablerIcons.map_pin,
          label: 'Pickup location',
          value: Text(rental?.address ?? selected.address),
        ),
        if (rental != null && rental.returnAddress != rental.address)
          _LocationDetail(
            icon: TablerIcons.flag,
            label: 'Return location',
            value: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rental.returnAddress),
                TextButton(
                  onPressed: () => directions(
                    context,
                    selected,
                    address: rental.returnAddress,
                  ),
                  child: const Text('Return directions'),
                ),
              ],
            ),
          ),
        _LocationDetail(
          icon: TablerIcons.circle_check,
          label: 'Rental status',
          value: StatusPill(selected.status),
        ),
        if (rental != null)
          _LocationDetail(
            icon: TablerIcons.calendar_event,
            label: 'Your rental period (Cebu time)',
            value: Text(
              '${dateLabel(rental.pickup)} to ${dateLabel(rental.end)}',
            ),
          ),
        const SizedBox(height: 6),
        FilledButton.icon(
          onPressed: () => directions(
            context,
            selected,
            address: rental != null && rental.address != selected.address
                ? rental.address
                : null,
          ),
          icon: const Icon(TablerIcons.directions),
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
        // Prefix invalidation also resubscribes the shared fleet:live stream.
        onPressed: () => setState(() => repo.cache.invalidate('fleet')),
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
      height: 66 + (MediaQuery.textScalerOf(context).scale(14) - 14) * 2,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: snapshot.hasData ? matches.length : 3,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (!snapshot.hasData) return const MapChipSkeleton();
          final car = matches[i];
          return OutlinedButton(
            onPressed: () => select(car),
            style: OutlinedButton.styleFrom(
              backgroundColor: car.id == selectedId ? roseTint : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 44,
                    child: VehiclePhoto(car.images.firstOrNull, height: 34),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 178),
                      child: Text(
                        '${car.plate} · ${car.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    StatusPill(car.status),
                  ],
                ),
                const SizedBox(width: 8),
                const Icon(TablerIcons.map_pin, size: 18),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LocationDetail extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget value;

  const _LocationDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: crimson),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              value,
            ],
          ),
        ),
      ],
    ),
  );
}
