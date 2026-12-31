import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/core/media/app_image_source.dart';
import 'package:luma_player/core/widgets/app_image.dart';
import 'package:luma_player/features/player/presentation/widgets/seek_feedback.dart';

final class _PreviewFeed extends FeedPlayerController {
  _PreviewFeed() : super(videos: const []);
  final requests = <int>[];
  final replies = <Completer<Uint8List?>>[];

  @override
  Future<Uint8List?> thumbnailAt(Duration position, {int maxSize = 240}) {
    requests.add(position.inMilliseconds);
    final next = Completer<Uint8List?>();
    replies.add(next);
    return next.future;
  }
}

void main() {
  final pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );
  const sample = Duration(milliseconds: 100);
  final preview = find.byKey(const Key('seek-preview'));
  Widget show(_PreviewFeed feed, int ms, {int generation = 1}) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: SeekFeedback(
          key: ValueKey(generation),
          feed: feed,
          startMs: 10000,
          targetMs: ms,
        ),
      ),
    ),
  );

  testWidgets(
    'a new target immediately invalidates a late or visible preview',
    (t) async {
      final feed = _PreviewFeed();
      addTearDown(feed.dispose);
      await t.pumpWidget(show(feed, 12000));
      await t.pump(sample);
      expect(feed.requests, [12000]);
      await t.pumpWidget(show(feed, 18000));
      // The first decode returns before the next request goes out.
      feed.replies.first.complete(pixel);
      await t.pump(const Duration(milliseconds: 16));
      expect(preview, findsNothing);
      expect(find.text('00:18'), findsOneWidget);
      expect(find.text('+00:08'), findsOneWidget);
      await t.pumpWidget(show(feed, 7000));
      await t.pump(sample);
      expect(feed.requests.last, 7000);
      feed.replies.last.complete(pixel);
      await t.pump(const Duration(milliseconds: 16));
      expect(preview, findsOneWidget);
      final image = t.widget<AppImage>(find.byType(AppImage));
      expect(image.fit, BoxFit.contain);
      expect((image.source! as AppMemoryImageSource).bytes, same(pixel));
      expect(find.text('−00:03'), findsOneWidget);
      await t.pumpWidget(show(feed, 7150));
      expect(preview, findsNothing);
      await t.pump(sample);
      feed.replies.last.complete(null);
      await t.pump();
      expect(preview, findsNothing);
      expect(find.text('00:07'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('busy decoder receives only the last pending target', (t) async {
    final feed = _PreviewFeed();
    addTearDown(feed.dispose);
    await t.pumpWidget(show(feed, 3000));
    await t.pump(sample);
    for (final target in [8000, 12500, 22000, 4100]) {
      await t.pumpWidget(show(feed, target));
      await t.pump(sample);
      expect(feed.requests, [3000]);
    }
    expect(find.text('00:04'), findsOneWidget);
    feed.replies.first.complete(pixel);
    await t.pump(sample);
    expect(preview, findsNothing);
    expect(feed.requests, [3000, 4100]);
    feed.replies.last.complete(pixel);
    await t.pump(const Duration(milliseconds: 16));
    expect(preview, findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'new selection, cancellation and disposal discard preview replies',
    (t) async {
      final feed = _PreviewFeed();
      addTearDown(feed.dispose);
      await t.pumpWidget(show(feed, 12000));
      await t.pump(sample);
      await t.pumpWidget(show(feed, 12000, generation: 2));
      await t.pump(sample);
      expect(feed.requests, [12000, 12000]);
      feed.replies.first.complete(pixel);
      await t.pump();
      expect(preview, findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      feed.replies.last.complete(pixel);
      await t.pump();
      await t.pumpWidget(show(feed, 8000, generation: 3));
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(sample);
      expect(feed.requests, hasLength(2));
      expect(t.takeException(), isNull);
    },
  );
}
