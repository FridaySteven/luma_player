import 'dart:math' as math;

enum QueueRepeat { off, single, all }

const holdSpeeds = [.1, .25, 2.0, 3.0, 4.0];

/// App-wide choices. A–B marks and temporary speed are local to a session.
abstract interface class PlaybackPreferences {
  bool get muted;
  bool get allowSoftwareVideo;
  Future<void> setSoftwareVideo(bool value);
  QueueRepeat get repeat;
  Future<void> setMuted(bool value);
  Future<void> setRepeat(QueueRepeat value);
}

enum SectionPoint { a, b }

typedef SectionMark = ({SectionPoint point, int ms});

enum MarkOutcome { pending, looping, invalid, cancelled }

/// Milliseconds on the original timeline. End is exclusive.
final class RepeatSection {
  const RepeatSection(this.startMs, this.endMs);
  static const minimumMs = 500;
  final int startMs;
  final int endMs;
  int get length => endMs - startMs;
  bool validFor(int duration) =>
      startMs >= 0 && endMs <= duration && length >= minimumMs;
  bool contains(int position) => position >= startMs && position < endMs;
  int clamp(int position) => position.clamp(startMs, endMs - 1);
}

int? neighborIndex(int current, int step, int count, QueueRepeat mode) {
  if (count <= 0) return null;
  final target = current + step;
  if (target >= 0 && target < count) return target;
  if (mode == QueueRepeat.all) return target % count;
  return null;
}

int? nextAtEnd(int current, int count, QueueRepeat mode) {
  if (mode == QueueRepeat.single) return current;
  return neighborIndex(current, 1, count, mode);
}

/// A full swipe moves at most two minutes, so long videos remain controllable.
/// The seek bar is always available for jumps across the entire movie.
int swipePosition({
  required int startMs,
  required int durationMs,
  required double fraction,
  RepeatSection? section,
}) {
  if (durationMs <= 0 || !fraction.isFinite) return startMs;
  final span = math.min(section?.length ?? durationMs, 120000);
  final target = startMs + (fraction * span).round();
  return section?.clamp(target) ?? target.clamp(0, durationMs);
}

String speedLabel(double value) =>
    '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×';

/// Parse up to millisecond precision without rounding through floating point.
int? parseClock(String hours, String minutes, String seconds) {
  final h = int.tryParse(hours.isEmpty ? '0' : hours);
  final m = int.tryParse(minutes.isEmpty ? '0' : minutes);
  final match = RegExp(r'^(\d{1,2})(?:[.,](\d{1,3}))?$').firstMatch(seconds);
  if (h == null ||
      h < 0 ||
      h > 999999 ||
      m == null ||
      m < 0 ||
      m >= 60 ||
      match == null) {
    return null;
  }
  final s = int.parse(match[1]!);
  if (s >= 60) return null;
  final ms = int.parse((match[2] ?? '').padRight(3, '0'));
  return Duration(
    hours: h,
    minutes: m,
    seconds: s,
    milliseconds: ms,
  ).inMilliseconds;
}
