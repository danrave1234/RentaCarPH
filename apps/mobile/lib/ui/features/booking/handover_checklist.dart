import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo_lightbox.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/handover_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/services/supabase_service.dart';

Future<void> showHandoverChecklist(
  BuildContext context,
  BookingRepository repository,
  Booking booking,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => DefaultTabController(
    length: 2,
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: SectionTitle('Handover Checklist'),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Pickup'),
              Tab(text: 'Return'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final stage in ['pickup', 'return'])
                  _HandoverStage(repository, booking, stage),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

class _HandoverStage extends StatefulWidget {
  const _HandoverStage(this.repository, this.booking, this.stage);
  final BookingRepository repository;
  final Booking booking;
  final String stage;

  @override
  State<_HandoverStage> createState() => _HandoverStageState();
}

class _HandoverStageState extends State<_HandoverStage>
    with AutomaticKeepAliveClientMixin {
  late var _record = _load();
  final _odometer = TextEditingController();
  final _notes = TextEditingController();
  final _photos = <Attachment>[];
  final _retained = <String>[];
  String? _fuel;
  bool _editing = false, _pickingPhoto = false;
  final _signed = <String, Future<String?>>{};

  Future<BookingHandover?> _load() async =>
      (await widget.repository.handovers(widget.booking.id))
          .where((row) => row.stage == widget.stage)
          .firstOrNull;

  void _reload() => setState(() {
    _editing = false;
    _photos.clear();
    _record = _load();
  });

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _odometer.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _pickingPhoto = true);
    try {
      final photo = await Attachment.choose(imageSource: ImageSource.gallery);
      if (mounted && photo != null) setState(() => _photos.add(photo));
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _save() async {
    final odometer = int.tryParse(_odometer.text.trim());
    if (_fuel == null || odometer == null || odometer < 0) {
      throw const FormatException(
        'Select a fuel level and enter a valid odometer reading.',
      );
    }
    await widget.repository.submitHandover(
      booking: widget.booking,
      stage: widget.stage,
      fuelLevel: _fuel!,
      odometerKm: odometer,
      notes: _notes.text,
      photos: List.of(_photos),
      retainedPhotoUrls: List.of(_retained),
    );
    if (!mounted) return;
    _fuel = null;
    _odometer.clear();
    _notes.clear();
    _retained.clear();
    _reload();
  }

  Future<String?> _sign(String path) async {
    try {
      return await widget.repository.signedHandoverPhotoUrl(path);
    } catch (_) {
      return null;
    }
  }

  Widget _thumbnails(List<String> paths, {bool removable = false}) {
    final urls = [
      for (final path in paths) _signed.putIfAbsent(path, () => _sign(path)),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var index = 0; index < urls.length; index++)
          Stack(
            children: [
              FutureBuilder(
                future: urls[index],
                builder: (_, snapshot) {
                  final url = snapshot.data;
                  return InkWell(
                    onTap: url == null
                        ? null
                        : () async {
                            final photos = (await Future.wait(urls)).nonNulls
                                .toList();
                            if (mounted) {
                              await showPhotoLightbox(
                                context,
                                photos,
                                initialPage: photos.indexOf(url),
                              );
                            }
                          },
                    child: SizedBox.square(
                      dimension: 80,
                      child: url == null
                          ? Center(
                              child:
                                  snapshot.connectionState ==
                                      ConnectionState.done
                                  ? const Icon(TablerIcons.photo_off)
                                  : const CircularProgressIndicator(),
                            )
                          : CachedNetworkImage(
                              imageUrl: url,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) =>
                                  const Icon(TablerIcons.photo_off),
                            ),
                    ),
                  );
                },
              ),
              if (removable)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton.filled(
                    tooltip: 'Remove photo',
                    icon: const Icon(TablerIcons.x, size: 16),
                    onPressed: () => setState(() => _retained.removeAt(index)),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder(
      future: _record,
      builder: (_, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: ActionButton(
              'Retry checklist',
              TablerIcons.refresh,
              () async => _reload(),
            ),
          );
        }
        final record = snapshot.data;
        return ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            16,
            18,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          children: [
            if (!_editing && record != null) ...[
              Text('Recorded by ${record.recordedRole}'),
              Text('Fuel Level: ${record.fuelLevel}'),
              Text('Odometer: ${record.odometerKm} km'),
              const Text('Condition Notes'),
              Text(
                record.conditionNotes.isEmpty
                    ? 'None recorded'
                    : record.conditionNotes,
              ),
              gap,
              _thumbnails(record.photoUrls),
              if (record.acknowledgedByRenter)
                const Text('Acknowledged by renter'),
              if (record.recordedRole == 'vendor' &&
                  !record.acknowledgedByRenter)
                ActionButton('Acknowledge Condition', TablerIcons.check, () async {
                  await widget.repository.acknowledgeHandover(
                    record.id,
                    widget.booking.id,
                  );
                  if (mounted) _reload();
                }),
              if (record.recordedRole == 'renter')
                OutlinedButton(
                  onPressed: () => setState(() {
                    _fuel = record.fuelLevel;
                    _odometer.text = record.odometerKm.toString();
                    _notes.text = record.conditionNotes;
                    _retained.addAll(record.photoUrls);
                    _editing = true;
                  }),
                  child: const Text('Edit Walkaround'),
                ),
            ] else ...[
              DropdownButtonFormField<String>(
                initialValue: _fuel,
                decoration: const InputDecoration(labelText: 'Fuel Level'),
                items: [
                  for (final fuel in BookingHandover.fuelLevels)
                    DropdownMenuItem(value: fuel, child: Text(fuel)),
                ],
                onChanged: (fuel) => setState(() => _fuel = fuel),
              ),
              gap,
              TextField(
                controller: _odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer (km)'),
              ),
              gap,
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Condition Notes'),
              ),
              gap,
              _thumbnails(_retained, removable: true),
              for (var index = 0; index < _photos.length; index++)
                ListTile(
                  leading: Image.memory(
                    _photos[index].bytes,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                  title: Text(_photos[index].name),
                  trailing: IconButton(
                    tooltip: 'Remove photo',
                    icon: const Icon(TablerIcons.x),
                    onPressed: () => setState(() => _photos.removeAt(index)),
                  ),
                ),
              ActionButton(
                'Add Photo (${_retained.length + _photos.length}/4)',
                TablerIcons.camera_plus,
                _retained.length + _photos.length < 4 ? _pickPhoto : null,
              ),
              ActionButton(
                'Save Walkaround',
                TablerIcons.check,
                _pickingPhoto ? null : _save,
              ),
            ],
          ],
        );
      },
    );
  }
}
