import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showPhotoLightbox(
  BuildContext context,
  List<String> photos, {
  int initialPage = 0,
}) => showDialog<void>(
  context: context,
  useSafeArea: false,
  builder: (_) => _PhotoLightbox(photos, initialPage),
);

class _PhotoLightbox extends StatefulWidget {
  const _PhotoLightbox(this.photos, this.initialPage);

  final List<String> photos;
  final int initialPage;

  @override
  State<_PhotoLightbox> createState() => _PhotoLightboxState();
}

class _PhotoLightboxState extends State<_PhotoLightbox> {
  late int _page = widget.initialPage;
  late final _controller = PageController(initialPage: _page);
  final _transform = TransformationController();
  final _pointers = <int>{};
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_updateZoom);
  }

  void _updateZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _pointerDown(PointerDownEvent event) {
    _pointers.add(event.pointer);
    if (_pointers.length == 2) setState(() {});
  }

  void _pointerFinished(PointerEvent event) {
    if (_pointers.remove(event.pointer) && _pointers.length == 1) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerDown: _pointerDown,
            onPointerUp: _pointerFinished,
            onPointerCancel: _pointerFinished,
            child: PageView.builder(
              controller: _controller,
              // Leave multi-touch and zoomed panning to the photo viewer.
              physics: _zoomed || _pointers.length > 1
                  ? const NeverScrollableScrollPhysics()
                  : null,
              itemCount: widget.photos.length,
              onPageChanged: (index) => setState(() => _page = index),
              itemBuilder: (_, index) => InteractiveViewer(
                transformationController: index == _page ? _transform : null,
                panEnabled: _zoomed,
                minScale: 1,
                maxScale: 4,
                child: SizedBox.expand(
                  child: CachedNetworkImage(
                    imageUrl: widget.photos[index],
                    fit: BoxFit.contain,
                    placeholder: (_, _) => const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                    errorWidget: (_, _, _) => const Center(
                      child: Text(
                        'Photo unavailable',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 12,
            child: IconButton.filled(
              tooltip: 'Close photo',
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(TablerIcons.x),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    '${_page + 1} / ${widget.photos.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
