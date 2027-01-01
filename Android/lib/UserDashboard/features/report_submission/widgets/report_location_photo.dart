import 'package:flutter/material.dart';

import '../../../../Map/features/campus_map/presentation/campus_location_image.dart';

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
  return CampusLocationImage(
    url: url,
    key: ValueKey('report-location-photo-$pinId'),
    semanticLabel: locationLabel,
  );
}
