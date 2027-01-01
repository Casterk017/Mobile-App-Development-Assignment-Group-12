import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/uts_campus_config.dart';
import '../data/models.dart';
import '../../../../UserDashboard/app/locale_controller.dart';
import 'campus_pin_icon.dart';
import 'campus_preview_camera.dart';

/// Both views use satellite imagery and one marker per saved campus location.
class CampusMapView extends StatefulWidget {
  const CampusMapView({
    super.key,
    required this.bounds,
    required this.pins,
    this.preview = false,
    this.locationEnabled = false,
    this.initialFocus,
    this.onPinTap,
    this.mapBuilder,
  });
  final LatLngBounds bounds;
  final LatLng? initialFocus;
  final List<BlockPinModel> pins;
  final bool preview, locationEnabled;
  final ValueChanged<String>? onPinTap;
  final Widget Function(GoogleMap map)? mapBuilder;
  @override
  State<CampusMapView> createState() => _CampusMapViewState();
}

class _CampusMapViewState extends State<CampusMapView> {
  BitmapDescriptor? _smallPin;
  GoogleMapController? _mapController;
  CampusPreviewCamera? _previewArea;
  CameraPosition? _previewPosition;
  bool _correctingPreview = false;
  bool _focusApplied = false, _userInteracted = false;
  bool _previewMoving = false;
  bool _zoomingPreview = false;
  final _pointers = <int>{};
  Offset? _pointerStart, _lastTap;
  DateTime? _pointerStartedAt, _lastTapAt;
  bool _pointerMoved = false;
  int _tapRevision = 0;
  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  CameraPosition _openingPosition(CampusPreviewCamera area) {
    final focus = widget.initialFocus;
    if (focus == null || !widget.bounds.contains(focus) || _userInteracted) {
      return area.initialPosition;
    }
    return area.constrain(CameraPosition(target: focus, zoom: 18));
  }

  @override
  void didUpdateWidget(covariant CampusMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFocus != widget.initialFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_applyOpeningFocus());
      });
    }
  }

  Future<void> _applyOpeningFocus() async {
    final area = _previewArea;
    final controller = _mapController;
    if (!mounted ||
        !widget.preview ||
        _focusApplied ||
        _userInteracted ||
        widget.initialFocus == null ||
        !widget.bounds.contains(widget.initialFocus!) ||
        area == null ||
        controller == null)
      return;
    _focusApplied = true;
    final next = _openingPosition(area);
    setState(() => _previewPosition = next);
    try {
      await controller.moveCamera(CameraUpdate.newCameraPosition(next));
    } catch (_) {
      // Closing a native map must not cause another capture or navigation.
    }
  }

  Future<void> _loadPin() async {
    try {
      final icon = await CampusPinIcon.load();
      if (mounted) setState(() => _smallPin = icon);
    } catch (_) {
      // Keep the standard red marker available if bitmap creation fails.
    }
  }

  void _pointerDown(PointerDownEvent event) {
    _userInteracted = true;
    _pointers.add(event.pointer);
    _lastTap = null;
    _lastTapAt = null;
    _tapRevision++;
    if (_pointers.length == 1) {
      _pointerStart = event.localPosition;
      _pointerStartedAt = DateTime.now();
      _pointerMoved = false;
    } else {
      _pointerMoved = true; // Pinching is navigation, never pin selection.
    }
  }

  void _pointerMove(PointerMoveEvent event) {
    if (_pointerStart != null &&
        (event.localPosition - _pointerStart!).distance > 6) {
      _pointerMoved = true;
    }
  }

  void _pointerUp(PointerUpEvent event) {
    if (_pointers.length == 1 &&
        !_pointerMoved &&
        _pointerStartedAt != null &&
        DateTime.now().difference(_pointerStartedAt!) <
            const Duration(milliseconds: 600)) {
      _lastTap = event.localPosition;
      _lastTapAt = DateTime.now();
    }
    _pointers.remove(event.pointer);
  }

  void _pointerCancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    _pointerMoved = true;
    _lastTap = null;
    _lastTapAt = null;
  }

  Future<void> _select(BlockPinModel pin) async {
    final controller = _mapController;
    final tap = _lastTap;
    final at = _lastTapAt;
    final revision = _tapRevision;
    _lastTap = null; // One pointer tap can activate at most one pin.
    _lastTapAt = null;
    if (controller == null ||
        tap == null ||
        at == null ||
        DateTime.now().difference(at) > const Duration(milliseconds: 750))
      return;
    final scale = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? MediaQuery.devicePixelRatioOf(context)
        : 1.0;
    try {
      final point = await controller.getScreenCoordinate(
        LatLng(pin.lat, pin.lng),
      );
      if (!mounted ||
          revision != _tapRevision ||
          !widget.pins.any(
            (p) => p.id == pin.id && p.lat == pin.lat && p.lng == pin.lng,
          ))
        return;
      final anchor = Offset(point.x / scale, point.y / scale);
      final local =
          tap -
          anchor +
          const Offset(CampusPinIcon.width / 2, CampusPinIcon.height);
      if (CampusPinIcon.contains(local)) widget.onPinTap?.call(pin.id);
    } catch (_) {
      // A stale/closing map must never navigate using an unverified touch.
    }
  }

  Future<void> _zoomPreview(double delta) async {
    _userInteracted = true;
    final area = _previewArea;
    final controller = _mapController;
    if (!widget.preview ||
        area == null ||
        controller == null ||
        _zoomingPreview)
      return;
    _lastTap = null;
    _lastTapAt = null;
    _tapRevision++;
    final current = _previewPosition ?? area.initialPosition;
    final next = area.constrain(
      CameraPosition(target: current.target, zoom: current.zoom + delta),
    );
    if ((next.zoom - current.zoom).abs() < .001) return;
    setState(() {
      _zoomingPreview = true;
      _previewPosition = next;
    });
    try {
      // One bounded camera update avoids a zoom animation fighting the
      // preview's edge-correction updates.
      await controller.moveCamera(CameraUpdate.newCameraPosition(next));
    } catch (_) {
      if (mounted) setState(() => _previewPosition = current);
    } finally {
      if (mounted) {
        setState(() => _zoomingPreview = false);
        unawaited(_keepPreviewInside());
      }
    }
  }

  void _onPreviewMove(CameraPosition position) {
    if (!mounted || !widget.preview) return;
    final zoomChanged =
        _previewPosition == null ||
        (_previewPosition!.zoom - position.zoom).abs() > .001;
    _previewMoving = true;
    _previewPosition = position;
    // Native target limits must change with zoom: a wider view needs a larger
    // inset from the campus edges. Panning alone does not rebuild the map.
    if (zoomChanged) setState(() {});
    // Let the native bounds handle the gesture. Moving the camera here fights
    // the finger and repeatedly snaps the preview back at the campus edge.
  }

  void _onPreviewIdle() {
    _previewMoving = false;
    unawaited(_keepPreviewInside());
  }

  Future<void> _keepPreviewInside() async {
    final controller = _mapController;
    final area = _previewArea;
    final position = _previewPosition;
    if (!mounted ||
        !widget.preview ||
        _correctingPreview ||
        _previewMoving ||
        _zoomingPreview ||
        controller == null ||
        area == null ||
        position == null)
      return;
    final safe = area.constrain(position);
    if ((safe.target.latitude - position.target.latitude).abs() < 1e-8 &&
        (safe.target.longitude - position.target.longitude).abs() < 1e-8 &&
        (safe.zoom - position.zoom).abs() < .001 &&
        position.bearing == 0 &&
        position.tilt == 0)
      return;
    _correctingPreview = true;
    try {
      // Only correct a settled camera (for rounding, zoom or viewport changes).
      // Never interrupt an active native drag or pinch gesture.
      await controller.moveCamera(CameraUpdate.newCameraPosition(safe));
      if (mounted && _previewPosition == position) _previewPosition = safe;
    } catch (_) {
      // A closing native map can reject an in-flight camera update.
    } finally {
      _correctingPreview = false;
      // A new gesture can start during this request. Its idle event, rather
      // than this completion, is responsible for checking its final position.
      if (mounted && _previewPosition != position && _previewPosition != safe) {
        unawaited(_keepPreviewInside());
      }
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final bounds = widget.bounds;
      CampusPreviewCamera? previewArea;
      if (widget.preview) {
        previewArea = CampusPreviewCamera(
          bounds: bounds,
          viewport: Size(size.maxWidth, size.maxHeight),
          pins: widget.pins.map((pin) => LatLng(pin.lat, pin.lng)).toList(),
        );
        final resized =
            _previewArea != null &&
            (_previewArea!.viewport != previewArea.viewport ||
                _previewArea!.bounds != bounds ||
                _previewArea!.initialPosition != previewArea.initialPosition);
        _previewArea = previewArea;
        if (resized) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(_keepPreviewInside());
          });
        }
      }
      final markers = widget.pins
          .map(
            (pin) => Marker(
              markerId: MarkerId(pin.id),
              position: LatLng(pin.lat, pin.lng),
              icon: _smallPin ?? BitmapDescriptor.defaultMarker,
              anchor: const Offset(.5, 1),
              consumeTapEvents: true,
              infoWindow: InfoWindow.noText,
              onTap: () => unawaited(_select(pin)),
            ),
          )
          .toSet();
      final map = GoogleMap(
        mapType: MapType.satellite,
        initialCameraPosition:
            (previewArea == null ? null : _openingPosition(previewArea)) ??
            CameraPosition(
              target: LatLng(
                (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
                (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
              ),
              zoom: 17,
            ),
        cameraTargetBounds: CameraTargetBounds(
          previewArea?.targetBounds(
                _previewPosition?.zoom ?? _openingPosition(previewArea).zoom,
              ) ??
              bounds,
        ),
        minMaxZoomPreference: widget.preview
            ? MinMaxZoomPreference(
                previewArea!.minimumZoom,
                UtsCampusConfig.maxZoom,
              )
            : const MinMaxZoomPreference(
                UtsCampusConfig.minZoom,
                UtsCampusConfig.maxZoom,
              ),
        onMapCreated: (controller) {
          if (!mounted) return;
          setState(() {
            _mapController = controller;
            if (widget.preview)
              _previewPosition ??= _previewArea == null
                  ? null
                  : _openingPosition(_previewArea!);
          });
          if (widget.preview) {
            unawaited(_applyOpeningFocus());
            unawaited(_keepPreviewInside());
          }
        },
        onCameraMove: widget.preview ? _onPreviewMove : null,
        onCameraMoveStarted: widget.preview
            ? () => _previewMoving = true
            : null,
        onCameraIdle: widget.preview ? _onPreviewIdle : null,
        liteModeEnabled: false,
        myLocationEnabled: !widget.preview && widget.locationEnabled,
        myLocationButtonEnabled: !widget.preview && widget.locationEnabled,
        mapToolbarEnabled: false,
        zoomControlsEnabled: !widget.preview,
        compassEnabled: !widget.preview,
        scrollGesturesEnabled: true,
        // Map drags must win against the dashboard's surrounding ListView.
        gestureRecognizers: {
          Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
        },
        zoomGesturesEnabled: true,
        rotateGesturesEnabled: !widget.preview,
        tiltGesturesEnabled: false,
        markers: markers,
      );
      final position =
          _previewPosition ??
          (previewArea == null ? null : _openingPosition(previewArea));
      final zoom = position?.zoom ?? 17;
      final s = CampusStrings.of(context);
      final colors = Theme.of(context).colorScheme;
      return Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            key: const ValueKey('campus-map-touch-surface'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: _pointerDown,
            onPointerMove: _pointerMove,
            onPointerUp: _pointerUp,
            onPointerCancel: _pointerCancel,
            child: widget.mapBuilder?.call(map) ?? map,
          ),
          if (widget.preview)
            Positioned(
              right: 10,
              bottom: 10,
              child: Material(
                color: colors.surface,
                elevation: 2,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const ValueKey('preview-zoom-in'),
                      tooltip: s.t('mapZoomIn'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed:
                          _mapController == null ||
                              _zoomingPreview ||
                              zoom >= UtsCampusConfig.maxZoom - .001
                          ? null
                          : () => unawaited(_zoomPreview(1)),
                      icon: const Icon(Icons.add),
                    ),
                    SizedBox(
                      width: 32,
                      child: Divider(height: 1, color: colors.outlineVariant),
                    ),
                    IconButton(
                      key: const ValueKey('preview-zoom-out'),
                      tooltip: s.t('mapZoomOut'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed:
                          _mapController == null ||
                              _zoomingPreview ||
                              zoom <= previewArea!.minimumZoom + .001
                          ? null
                          : () => unawaited(_zoomPreview(-1)),
                      icon: const Icon(Icons.remove),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
