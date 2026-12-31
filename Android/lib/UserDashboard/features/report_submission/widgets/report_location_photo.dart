import 'package:flutter/material.dart';

/// Uses the same admin-managed image list as the location-details popup.
/// Location photos are display-only and never become incident attachments.
Widget? reportLocationPhotoFor(
  String? pinId, {
  required String locationLabel,
  required List<String> imageUrls,
}) {
  if (imageUrls.isEmpty) return null;
  final url = imageUrls.first.trim();
  final uri = Uri.tryParse(url);
  if (uri == null ||
      !uri.hasAuthority ||
      (uri.scheme != 'https' && uri.scheme != 'http'))
    return null;
  return Image.network(
    url,
    key: ValueKey('report-location-photo-$pinId'),
    fit: BoxFit.cover,
    alignment: Alignment.center,
    cacheWidth: 640,
    semanticLabel: locationLabel,
    errorBuilder: (context, error, stack) =>
        ColoredBox(color: Colors.white.withValues(alpha: .12)),
  );
}
