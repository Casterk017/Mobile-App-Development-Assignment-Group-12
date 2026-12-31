import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';

/// A compact location header with a diagonal slot for future campus photos.
class ReportLocationBanner extends StatelessWidget {
  const ReportLocationBanner({
    super.key,
    required this.location,
    this.photo,
    this.onViewDetails,
    this.enabled = true,
  });
  final String location;
  final Widget? photo;
  final VoidCallback? onViewDetails;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return LayoutBuilder(
      builder: (context, constraints) {
        return DecoratedBox(
          decoration: CampusColors.heroDecoration(context, radius: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const ValueKey('report-location-details'),
                onTap: enabled ? onViewDetails : null,
                child: Semantics(
                  label: onViewDetails == null
                      ? null
                      : CampusStrings.of(context).t('mapLocationDetails'),
                  child: Stack(
                    children: [
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: constraints.maxWidth * .46,
                        child: ClipPath(
                          clipper: const _LocationPhotoClipper(),
                          child: CustomPaint(
                            foregroundPainter: _LocationSlashPainter(),
                            child:
                                photo ??
                                ColoredBox(
                                  key: const ValueKey(
                                    'report-location-photo-placeholder',
                                  ),
                                  color: Colors.white.withValues(alpha: .12),
                                ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 62),
                        child: SizedBox(
                          width: constraints.maxWidth * .60,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Tooltip(
                                    message: location,
                                    child: Text(
                                      location,
                                      maxLines: largeText ? null : 3,
                                      overflow: largeText
                                          ? null
                                          : TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontSize: 13,
                                            height: 1.3,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LocationPhotoClipper extends CustomClipper<Path> {
  const _LocationPhotoClipper();
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width * .20, size.height)
    ..close();
  @override
  bool shouldReclip(_LocationPhotoClipper oldClipper) => false;
}

class _LocationSlashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(size.width * .20, size.height),
      Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LocationSlashPainter oldDelegate) => false;
}
