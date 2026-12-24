import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/features/player/data/playback_preferences.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Software fallback preference survives a relaunch', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = LocalPlaybackPreferences(store);
    expect(prefs.allowSoftwareVideo, isTrue);
    await prefs.setSoftwareVideo(false);
    await store.reload();
    expect(LocalPlaybackPreferences(store).allowSoftwareVideo, isFalse);
  });

  test('Missing, obsolete or malformed settings use safe defaults', () async {
    for (final values in <Map<String, Object>>[
      {},
      {'player.muted': 'wrong', 'player.repeat': 'obsolete'},
      {'player.muted': 5, 'player.repeat': true},
    ]) {
      SharedPreferences.setMockInitialValues(values);
      final prefs = LocalPlaybackPreferences(
        await SharedPreferences.getInstance(),
      );
      expect(prefs.muted, isFalse);
      expect(prefs.repeat, QueueRepeat.off);
    }
  });

  test(
    'Rapid changes are visible immediately and the last tap survives reload',
    () async {
      SharedPreferences.setMockInitialValues({'library.view': 'grid'});
      final storage = await SharedPreferences.getInstance();
      final prefs = LocalPlaybackPreferences(storage);
      final pending = [
        prefs.setMuted(true),
        prefs.setRepeat(QueueRepeat.single),
        prefs.setMuted(false),
        prefs.setRepeat(QueueRepeat.off),
        prefs.setMuted(true),
        prefs.setRepeat(QueueRepeat.all),
      ];
      expect(prefs.muted, isTrue);
      expect(prefs.repeat, QueueRepeat.all);
      final immediately = session(preferences: prefs);
      expect(immediately.feed.muted, isTrue);
      expect(immediately.repeat, QueueRepeat.all);
      immediately.dispose();
      await Future.wait(pending);
      await storage.reload();
      final restored = LocalPlaybackPreferences(storage);
      expect(restored.muted, isTrue);
      expect(restored.repeat, QueueRepeat.all);
      expect(storage.getString('library.view'), 'grid');
      await restored.setMuted(false);
      for (final mode in QueueRepeat.values) {
        await restored.setRepeat(mode);
        await storage.reload();
        final next = LocalPlaybackPreferences(storage);
        expect(next.muted, isFalse);
        expect(next.repeat, mode);
      }
    },
  );

  test(
    'Speaker and slider save mute independently of temporary gain and speed',
    () async {
      final prefs = MemoryPlaybackPreferences();
      final feed = TestFeed();
      final first = session(feed: feed, preferences: prefs);
      await first.start();
      feed.report(2400);
      feed.setVolume(.4);
      feed.setVolume(.15);
      expect(prefs.muteWrites, 0);
      feed.setVolume(0);
      expect(prefs.muted, isTrue);
      expect(prefs.muteWrites, 1);
      feed.setVolume(0);
      feed.report(3300);
      first.beginHold();
      first.endHold();
      expect(prefs.muteWrites, 1);
      feed.toggleMute();
      expect(feed.volume, .15);
      expect(prefs.muted, isFalse);
      feed.toggleMute();
      first.setRepeat(QueueRepeat.all);
      first.dispose();
      final next = session(index: 2, preferences: prefs);
      expect(next.feed.muted, isTrue);
      await next.start();
      expect(next.feed.muted, isTrue);
      expect(next.next, 0);
      next.feed.setVolume(.25);
      expect(prefs.muted, isFalse);
      next.dispose();
      final last = session(preferences: prefs);
      expect(last.feed.muted, isFalse);
      expect(last.feed.volume, 1);
      expect(last.repeat, QueueRepeat.all);
      last.dispose();
    },
  );

  for (final mode in QueueRepeat.values) {
    test(
      'A–B overrides ${mode.name} only while its section is active',
      () async {
        final prefs = MemoryPlaybackPreferences()..repeat = mode;
        final feed = TestFeed();
        final player = session(feed: feed, preferences: prefs);
        await player.start();
        feed.report(250);
        expect(feed.loop, mode == QueueRepeat.single);
        player.setSection(const RepeatSection(500, 1900));
        expect(player.repeat, QueueRepeat.off);
        expect(feed.loop, isFalse);
        expect(prefs.repeat, mode);
        player.setSection(null);
        expect(player.repeat, mode);
        expect(feed.loop, mode == QueueRepeat.single);
        player.setSection(const RepeatSection(500, 1900));
        await player.open(1);
        expect(player.section, isNull);
        expect(player.repeat, mode);
        expect(feed.loop, mode == QueueRepeat.single);
        feed.report(1200);
        player.setSection(const RepeatSection(500, 1900));
        player.setRepeat(QueueRepeat.off);
        expect(player.section, isNull);
        expect(prefs.repeat, QueueRepeat.off);
        expect(feed.loop, isFalse);
        player.dispose();
      },
    );
  }

  test('Write failure reports the setting and keeps playback usable', () async {
    final prefs = MemoryPlaybackPreferences()..fail = true;
    final feed = TestFeed();
    final p = session(feed: feed, preferences: prefs);
    await p.start();
    feed.report(1800);
    p.setRepeat(QueueRepeat.single);
    feed.toggleMute();
    await Future<void>.delayed(Duration.zero);
    expect(p.takePreferenceNotice(), isTrue);
    expect(p.takePreferenceNotice(), isFalse);
    expect(p.takeWriteNotice(), isFalse);
    expect(feed.loop, isTrue);
    expect(feed.muted, isTrue);
    expect(p.intended, isTrue);
    prefs.fail = false;
    p.setRepeat(QueueRepeat.all);
    feed.toggleMute();
    expect(prefs.repeat, QueueRepeat.all);
    expect(prefs.muted, isFalse);
    prefs.fail = true;
    p.setRepeat(QueueRepeat.single);
    p.dispose();
    await Future<void>.delayed(Duration.zero);
  });
}
