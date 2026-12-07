import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Views bytes already authorised by the owning media reader; no public URLs.
class PhotoPreview extends StatelessWidget {
  const PhotoPreview({
    required this.bytes,
    required this.child,
    this.showWholeImage = false,
    this.footer,
    this.onTap,
    this.loadFull,
    super.key,
  });
  final Uint8List bytes;
  final Widget child;
  final bool showWholeImage;
  final Widget? footer;
  final VoidCallback? onTap;
  final Future<Uint8List> Function()? loadFull;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: onTap == null ? 'Open photo preview' : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap:
              onTap ??
              () {
                final full = loadFull?.call();
                showDialog<void>(
                  context: context,
                  builder: (context) {
                    if (full == null) return _photoDialog(context, bytes);
                    return FutureBuilder<Uint8List>(
                      future: full,
                      builder: (context, snapshot) {
                        return _photoDialog(context, snapshot.data ?? bytes);
                      },
                    );
                  },
                );
              },
          child: child,
        ),
      ),
    );
  }

  Widget _photoDialog(BuildContext context, Uint8List bytes) =>
      Dialog.fullscreen(
        backgroundColor: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Image.memory(bytes, fit: BoxFit.cover),
              ),
            ),
            ColoredBox(color: Colors.black.withValues(alpha: .65)),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  72,
                  24,
                  footer == null ? 48 : 96,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side = constraints.maxWidth < constraints.maxHeight
                        ? constraints.maxWidth
                        : constraints.maxHeight;
                    final image = Image.memory(
                      bytes,
                      fit: showWholeImage ? BoxFit.contain : BoxFit.cover,
                      semanticLabel: 'Full photo',
                    );
                    return Center(
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: showWholeImage
                            ? SizedBox(
                                width: constraints.maxWidth,
                                height: constraints.maxHeight,
                                child: image,
                              )
                            : SizedBox.square(
                                dimension: side.clamp(0, 440),
                                child: ClipOval(child: image),
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (footer != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: footer!,
                  ),
                ),
              ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: IconButton.filled(
                    tooltip: 'Close photo preview',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: .35),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
