String timeLabel(int ms, {bool tenths = false}) {
  if (ms < 0) ms = 0;
  final seconds = ms ~/ 1000;
  final hours = seconds ~/ 3600;
  String pad(int n) => n.toString().padLeft(2, '0');
  final clock = '${pad((seconds ~/ 60) % 60)}:${pad(seconds % 60)}';
  final value = hours > 0 ? '$hours:$clock' : clock;
  return tenths ? '$value.${(ms % 1000) ~/ 100}' : value;
}

/// Preserve sub-second progress without adding decimals to longer labels.
String watchTimeLabel(int ms) =>
    ms > 0 && ms < 1000 ? preciseTimeLabel(ms) : timeLabel(ms);

String preciseTimeLabel(int ms) {
  final fraction = (ms % 1000)
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${timeLabel(ms)}.${fraction.isEmpty ? '0' : fraction}';
}
