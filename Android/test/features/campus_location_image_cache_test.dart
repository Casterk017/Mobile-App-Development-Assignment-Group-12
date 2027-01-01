import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/campus_location_image_cache.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_location_image.dart';

void main() {
  late Directory root;
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('campus-image-cache-');
  });
  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'location photo survives a new cache instance without a network request',
    () async {
      var calls = 0;
      final online = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async {
          calls++;
          return png;
        },
      );
      final saved = await online.load('https://campus.test/library.jpg');
      expect(await saved!.readAsBytes(), png);
      final offline = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async {
          calls++;
          throw const SocketException('offline');
        },
      );
      final restored = await offline.load('https://campus.test/library.jpg');
      expect(await restored!.readAsBytes(), png);
      expect(calls, 1);
      expect(
        (await offline.load(
          'https://campus.test/library.jpg',
          refresh: true,
        ))!.path,
        restored.path,
      );
      expect(await restored.readAsBytes(), png);
      expect(calls, 2);
    },
  );

  test(
    'admin replacements update saved bytes and changed URLs stay separate',
    () async {
      var content = Uint8List.fromList([1, 2, 3]);
      final cache = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async => content,
      );
      final original = await cache.load('https://campus.test/a.jpg');
      content = Uint8List.fromList([4, 5, 6]);
      await cache.prefetch(['https://campus.test/a.jpg']);
      expect(await original!.readAsBytes(), [4, 5, 6]);
      final changed = await cache.load('https://campus.test/b.jpg');
      expect(changed!.path, isNot(original.path));
      expect(await changed.readAsBytes(), [4, 5, 6]);
    },
  );

  test(
    'simultaneous banner and popup requests share one bounded download',
    () async {
      var calls = 0;
      final cache = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async {
          calls++;
          return png;
        },
      );
      final files = await Future.wait(
        List.generate(5, (_) => cache.load('https://campus.test/a.jpg')),
      );
      expect(calls, 1);
      expect(files.map((f) => f!.path).toSet(), hasLength(1));
      expect(await cache.load('file:///private/photo'), isNull);
      expect(await cache.load('invalid'), isNull);
    },
  );

  test('oversized downloads keep the previous cached image and cache retention is bounded', () async {
    var oversized = false;
    final cache = CampusLocationImageCache(
      directory: () async => root,
      maxFiles: 2,
      fetch: (_) async =>
          oversized ? Uint8List(CampusLocationImageCache.maxBytes + 1) : png,
    );
    final original = await cache.load('https://campus.test/a.jpg');
    oversized = true;
    expect(
      (await cache.load('https://campus.test/a.jpg', refresh: true))!.path,
      original!.path,
    );
    expect(await original.readAsBytes(), png);
    oversized = false;
    await cache.load('https://campus.test/b.jpg');
    await cache.load('https://campus.test/c.jpg');
    await cache.prefetch([]);
    expect(await root.list().where((f) => f.path.endsWith('.image')).length, 2);
  });

  testWidgets(
    'saved location image renders from disk after memory cache is cleared',
    (tester) async {
      final first = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async => png,
      );
      await tester.runAsync(
        () => first.load('https://campus.test/library.jpg'),
      );
      PaintingBinding.instance.imageCache.clear();
      var networkCalls = 0;
      final offline = CampusLocationImageCache(
        directory: () async => root,
        fetch: (_) async {
          networkCalls++;
          throw const SocketException('offline');
        },
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              width: 200,
              height: 100,
              child: CampusLocationImage(
                url: 'https://campus.test/library.jpg',
                cache: offline,
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      await tester.pumpAndSettle();
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as ResizeImage).imageProvider, isA<FileImage>());
      expect(networkCalls, 0);
      await tester.runAsync(
        () => precacheImage(image.image, tester.element(find.byType(Image))),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    },
  );
}
