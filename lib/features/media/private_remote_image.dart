import 'package:hocalist/components/hocalist_loading_indicator.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/phase2/media/image_gateway.dart';
import 'photo_preview.dart';

class PrivateRemoteImage extends StatefulWidget {
  const PrivateRemoteImage({
    required this.id,
    this.size = 100,
    this.height,
    this.read,
    this.showWholeImage = false,
    this.previewFooter,
    this.onPhotoTap,
    this.imageBuilder,
    super.key,
  });
  final String id;
  final double size;
  final double? height;
  final Future<Uint8List> Function(String id)? read;
  final bool showWholeImage;
  final Widget? previewFooter;
  final VoidCallback? onPhotoTap;
  final Widget Function(Uint8List bytes)? imageBuilder;
  @override
  State<PrivateRemoteImage> createState() => _PrivateRemoteImageState();
}

class _PrivateRemoteImageState extends State<PrivateRemoteImage> {
  late Future<Uint8List> loading;
  Uint8List? bytes;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    final run = ++generation;
    loading =
        Future.sync(
          () =>
              widget.read?.call(widget.id) ??
              ImageGateway(Supabase.instance.client).read(widget.id),
        ).then((value) {
          if (mounted && run == generation) bytes = value;
          return value;
        });
    // A retry may fail before the next frame attaches the FutureBuilder.
    // Keep its error for the inline state without an unhandled async error.
    loading.ignore();
  }

  @override
  void didUpdateWidget(covariant PrivateRemoteImage old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      evict();
      load();
    }
  }

  void evict() {
    if (bytes != null) MemoryImage(bytes!).evict();
    bytes = null;
  }

  @override
  void dispose() {
    generation++;
    evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.height ?? widget.size,
    child: FutureBuilder<Uint8List>(
      future: loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData) {
          final bytes = snapshot.data!;
          return widget.imageBuilder?.call(bytes) ?? PhotoPreview(
            bytes: bytes,
            showWholeImage: widget.showWholeImage,
            footer: widget.previewFooter,
            onTap: widget.onPhotoTap,
            child: Image.memory(bytes, fit: BoxFit.cover),
          );
        }
        if (snapshot.hasError) {
          return Center(child: IconButton(
            tooltip: 'Retry photo',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => setState(load),
            icon: const Icon(Icons.refresh_rounded, size: 22),
          ));
        }
        return const Center(child: HocalistLoadingIndicator());
      },
    ),
  );
}
