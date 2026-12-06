import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'private_remote_image.dart';

/// A swipeable viewer that reads each photo through the private media gateway.
class PrivatePhotoGallery extends StatefulWidget {
  const PrivatePhotoGallery({
    required this.ids,
    required this.initialIndex,
    required this.onPageChanged,
    this.read,
    super.key,
  });

  final List<String> ids;
  final int initialIndex;
  final ValueChanged<int> onPageChanged;
  final Future<Uint8List> Function(String id)? read;

  @override
  State<PrivatePhotoGallery> createState() => _PrivatePhotoGalleryState();
}

class _PrivatePhotoGalleryState extends State<PrivatePhotoGallery> {
  late var _index = widget.initialIndex;
  late final _pages = PageController(initialPage: _index);
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_updateZoom);
  }

  void _updateZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (_zoomed != zoomed) setState(() => _zoomed = zoomed);
  }

  void _changePage(int index) {
    _transform.value = Matrix4.identity();
    setState(() => _index = index);
    widget.onPageChanged(index);
  }

  @override
  void dispose() {
    _pages.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: SafeArea(
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IconButton(
              tooltip: 'Close photo preview',
              color: Colors.white,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => PageView.builder(
                controller: _pages,
                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                onPageChanged: _changePage,
                itemCount: widget.ids.length,
                itemBuilder: (context, index) => Theme(
                  data: ThemeData.dark(),
                  child: PrivateRemoteImage(
                    id: widget.ids[index],
                    size: constraints.maxWidth,
                    height: constraints.maxHeight,
                    read: widget.read,
                    imageBuilder: (bytes) {
                      final image = Image.memory(bytes, fit: BoxFit.contain,
                        semanticLabel: 'Photo ${index + 1} of ${widget.ids.length}');
                      if (index != _index) return image;
                      return InteractiveViewer(
                        transformationController: _transform,
                        panEnabled: _zoomed,
                        maxScale: 5,
                        child: SizedBox.expand(child: image),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (widget.ids.length > 1)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('${_index + 1} of ${widget.ids.length}',
                style: const TextStyle(color: Colors.white),
                semanticsLabel: 'Viewing photo ${_index + 1} of ${widget.ids.length}'),
            ),
        ],
      ),
    ),
  );
}
