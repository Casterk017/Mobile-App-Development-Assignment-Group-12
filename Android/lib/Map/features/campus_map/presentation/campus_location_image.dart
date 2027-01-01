import 'dart:io';

import 'package:flutter/material.dart';

import '../data/campus_location_image_cache.dart';

/// The report banner and location popup share the same persistent image copy.
class CampusLocationImage extends StatefulWidget {
  const CampusLocationImage({
    super.key,
    required this.url,
    this.width,
    this.semanticLabel,
    this.imageKey,
    this.cache,
  });
  final String url;
  final double? width;
  final String? semanticLabel;
  final Key? imageKey;
  final CampusLocationImageCache? cache;
  @override
  State<CampusLocationImage> createState() => _CampusLocationImageState();
}

class _CampusLocationImageState extends State<CampusLocationImage> {
  Future<File?>? _saved;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CampusLocationImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.cache != widget.cache) _load();
  }

  void _load() {
    _saved = widget.cache != null || CampusLocationImageCache.supported
        ? (widget.cache ?? CampusLocationImageCache.instance)
              .load(widget.url)
              .then((file) async {
                if (file != null) {
                  await ResizeImage.resizeIfNeeded(
                    640,
                    null,
                    FileImage(file),
                  ).evict();
                }
                return file;
              })
        : null;
  }

  Widget _placeholder(BuildContext context) => Container(
    width: widget.width,
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    alignment: Alignment.center,
    child: const Icon(Icons.image_outlined),
  );
  Widget _network(BuildContext context) => Image.network(
    widget.url,
    key: widget.imageKey,
    width: widget.width,
    fit: BoxFit.cover,
    cacheWidth: 640,
    semanticLabel: widget.semanticLabel,
    errorBuilder: (context, _, _) => _placeholder(context),
  );
  @override
  Widget build(BuildContext context) {
    if (_saved == null) return _network(context);
    return FutureBuilder<File?>(
      future: _saved,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return _placeholder(context);
        final file = snapshot.data;
        return file == null
            ? _network(context)
            : Image.file(
                file,
                key: widget.imageKey,
                width: widget.width,
                fit: BoxFit.cover,
                cacheWidth: 640,
                semanticLabel: widget.semanticLabel,
                errorBuilder: (context, _, _) => _placeholder(context),
              );
      },
    );
  }
}
