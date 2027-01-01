import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:typed_data';

import 'package:flutter/material.dart';

/// A shared display for the server photo, with a safe initials fallback.
class StudentProfileAvatar extends StatelessWidget {
  const StudentProfileAvatar({
    super.key,
    required this.name,
    this.url,
    this.previewBytes,
    this.radius = 24,
  });
  final String name;
  final String? url;
  final Uint8List? previewBytes;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first))
        .join()
        .toUpperCase();
    final fallback = Center(
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(
          fontSize: radius * .65,
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
    final uri = Uri.tryParse(url?.trim() ?? '');
    final valid =
        uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' || uri.scheme == 'http');
    final local = !kIsWeb && uri?.scheme == 'file' && uri!.path.isNotEmpty;
    return Semantics(
      image: valid || local || previewBytes != null,
      label: name,
      child: Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: ClipOval(
          child: previewBytes != null
              ? Image.memory(
                  previewBytes!,
                  fit: BoxFit.cover,
                  width: radius * 2,
                  height: radius * 2,
                  cacheWidth: (radius * 6).round(),
                  errorBuilder: (context, error, stack) => fallback,
                )
              : local
              ? Image.file(
                  File.fromUri(uri),
                  fit: BoxFit.cover,
                  width: radius * 2,
                  height: radius * 2,
                  errorBuilder: (_, _, _) => fallback,
                )
              : valid
              ? Image.network(
                  uri.toString(),
                  fit: BoxFit.cover,
                  width: radius * 2,
                  height: radius * 2,
                  cacheWidth: (radius * 6).round(),
                  frameBuilder: (context, child, frame, sync) =>
                      frame == null ? fallback : child,
                  errorBuilder: (context, error, stack) => fallback,
                )
              : fallback,
        ),
      ),
    );
  }
}
