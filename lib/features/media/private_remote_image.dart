import 'package:hocalist/components/hocalist_loading_indicator.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/phase2/media/image_gateway.dart';
import 'photo_preview.dart';
import '../../data/home_read_cache.dart';

class PrivateRemoteImage extends StatefulWidget {
  const PrivateRemoteImage({
    required this.id,
    this.size = 100,
    this.height,
    this.read,
    this.showWholeImage = false,
    this.dashboardThumbnail = false,
    this.previewOnTap = true,
    this.previewFooter,
    this.onPhotoTap,
    this.imageBuilder,
    this.placeholder,
    super.key,
  });
  final String id;
  final double size;
  final double? height;
  final Future<Uint8List> Function(String id)? read;
  final bool showWholeImage;
  final bool dashboardThumbnail;
  final bool previewOnTap;
  final Widget? previewFooter;
  final VoidCallback? onPhotoTap;
  final Widget Function(Uint8List bytes)? imageBuilder;
  final Widget? placeholder;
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
    final id = widget.id;
    final read = widget.read;
    Future<Uint8List> loadPhoto() =>
        read?.call(id) ?? ImageGateway(Supabase.instance.client).read(id);
    loading =
        Future.sync(() {
          final user =
              homeCacheEnabled &&
                  widget.dashboardThumbnail &&
                  widget.read == null
              ? Supabase.instance.client.auth.currentUser?.id
              : null;
          return user == null
              ? loadPhoto()
              : HomeReadCache.instance.thumbnail(user, id, loadPhoto);
        }).then((value) {
          if (mounted && run == generation) bytes = value;
          return value;
        });
    // A retry may fail before the next frame attaches the FutureBuilder.
    // Keep its error for the inline state without an unhandled async error.
    loading.ignore();
  }

  Future<Uint8List> _readFull() =>
      widget.read?.call(widget.id) ??
      ImageGateway(Supabase.instance.client).read(widget.id);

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
          if (widget.imageBuilder case final builder?) return builder(bytes);
          final image = Image.memory(
            bytes,
            fit: BoxFit.cover,
            cacheWidth: homeStartupOptimized && widget.dashboardThumbnail
                ? 480
                : null,
          );
          if (!widget.previewOnTap) return image;
          return PhotoPreview(
            bytes: bytes,
            showWholeImage: widget.showWholeImage,
            footer: widget.previewFooter,
            onTap: widget.onPhotoTap,
            loadFull: homeCacheEnabled && widget.dashboardThumbnail
                ? _readFull
                : null,
            child: image,
          );
        }
        if (snapshot.hasError) {
          if (widget.placeholder case final placeholder?) return placeholder;
          return Center(
            child: IconButton(
              tooltip: 'Retry photo',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: () => setState(load),
              icon: const Icon(Icons.refresh_rounded, size: 22),
            ),
          );
        }
        return widget.placeholder ??
            const Center(child: HocalistLoadingIndicator());
      },
    ),
  );
}
