import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Device copies of admin-managed campus photos. Never incident attachments or
/// Google map tiles. URL changes get separate files; reconnect refreshes copies.
class CampusLocationImageCache {
  CampusLocationImageCache({
    Future<Directory> Function()? directory,
    Future<Uint8List> Function(Uri)? fetch,
    this.maxFiles = 120,
  }) : _directory = directory ?? _deviceDirectory,
       _fetch = fetch ?? _download;

  static final instance = CampusLocationImageCache();
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  static Future<Directory> _deviceDirectory() async => Directory(
    '${(await getApplicationSupportDirectory()).path}/campus-location-photos',
  );
  final Future<Directory> Function() _directory;
  final Future<Uint8List> Function(Uri) _fetch;
  final int maxFiles;
  final _inFlight = <String, Future<File?>>{};
  static const maxBytes = 8 * 1024 * 1024;

  static Uri? imageUri(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
            uri.hasAuthority &&
            (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri
        : null;
  }

  // Stable across launches; String.hashCode does not provide that guarantee.
  static String _key(String url) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = (BigInt.one << 64) - BigInt.one;
    for (final byte in utf8.encode(url)) {
      hash = ((hash ^ BigInt.from(byte)) * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  Future<File?> load(String url, {bool refresh = false}) {
    final clean = url.trim();
    if (imageUri(clean) == null) return Future.value();
    final active = _inFlight[clean];
    if (active != null) return active;
    final future = _load(clean, refresh);
    _inFlight[clean] = future;
    future.then((_) {
      if (identical(_inFlight[clean], future)) _inFlight.remove(clean);
    });
    return future;
  }

  Future<File?> _load(String url, bool refresh) async {
    File? cached;
    File? temporary;
    try {
      final root = await _directory();
      await root.create(recursive: true);
      final file = File('${root.path}/${_key(url)}.image');
      if (await file.exists() && await file.length() > 0) cached = file;
      if (cached != null && !refresh) return cached;
      final bytes = await _fetch(imageUri(url)!)
          .timeout(const Duration(seconds: 10));
      if (bytes.isEmpty || bytes.length > maxBytes) return cached;
      temporary = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.part',
      );
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
      return file;
    } catch (_) {
      // Keep a previous valid copy if the device is offline or storage fails.
      return cached;
    } finally {
      try {
        if (temporary != null && await temporary.exists())
          await temporary.delete();
      } catch (_) {}
    }
  }

  /// Bounded concurrency; location pictures never delay map/report navigation.
  Future<void> prefetch(Iterable<String> urls) async {
    final unique = urls
        .map((u) => u.trim())
        .where((u) => imageUri(u) != null)
        .toSet()
        .take(maxFiles)
        .toList();
    for (var i = 0; i < unique.length; i += 3) {
      await Future.wait(
        unique.skip(i).take(3).map((u) => load(u, refresh: true)),
      );
    }
    try {
      final root = await _directory();
      final files = await root
          .list()
          .where((f) => f is File && f.path.endsWith('.image'))
          .cast<File>()
          .toList();
      final dated = <File, DateTime>{};
      for (final file in files) {
        dated[file] = await file.lastModified();
      }
      files.sort((a, b) => dated[b]!.compareTo(dated[a]!));
      for (final file in files.skip(maxFiles)) {
        await file.delete();
      }
    } catch (_) {}
  }

  static Future<Uint8List> _download(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      return await (() async {
        final request = await client.getUrl(uri);
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok ||
            response.contentLength > maxBytes) {
          throw const HttpException('Location photo unavailable.');
        }
        final type = response.headers.contentType?.mimeType;
        if (type != null &&
            !type.startsWith('image/') &&
            type != 'application/octet-stream') {
          throw const HttpException('Invalid location photo.');
        }
        final data = BytesBuilder(copy: false);
        await for (final chunk in response) {
          if (data.length + chunk.length > maxBytes) {
            throw const HttpException('Location photo too large.');
          }
          data.add(chunk);
        }
        return data.takeBytes();
      })().timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }
}
