import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/media/app_image_source.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_image.dart';

/// Both the timeline and the picture drag use this preview. The clock responds
/// to every move, even when the decoder cannot supply a matching picture.
final class SeekFeedback extends StatefulWidget {
  const SeekFeedback({
    required this.feed,
    required this.targetMs,
    required this.startMs,
    super.key,
  });

  final FeedPlayerController feed;
  final int targetMs;
  final int startMs;

  @override
  State<SeekFeedback> createState() => _SeekFeedbackState();
}

final class _SeekFeedbackState extends State<SeekFeedback> {
  Timer? _sample;
  bool _reading = false;
  Uint8List? _image;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(SeekFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.targetMs == oldWidget.targetMs &&
        widget.feed == oldWidget.feed) {
      return;
    }
    // Invalidate the displayed frame and outstanding read on the move itself.
    // An old result can arrive before the next native request is submitted.
    _image = null;
    _revision++;
    _schedule();
  }

  void _schedule() {
    // Keep one decoder request in flight. A burst of moves replaces the
    // pending target without starting another decoder for every event.
    if (_reading || _sample?.isActive == true) return;
    _sample = Timer(const Duration(milliseconds: 80), () async {
      _reading = true;
      final revision = _revision;
      final image = await widget.feed.thumbnailAt(
        Duration(milliseconds: widget.targetMs),
        maxSize: 320,
      );
      _reading = false;
      if (!mounted) return;
      if (revision != _revision) {
        _schedule();
      } else if (image != null) {
        setState(() => _image = image);
      }
    });
  }

  @override
  void dispose() {
    _sample?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.targetMs - widget.startMs;
    final compact = MediaQuery.sizeOf(context).height < 475;
    final height = compact ? 42.0 : 58.0;
    final aspect = widget.feed.value.aspectRatio.clamp(.5, 2.0);
    return Container(
      key: const Key('seek-feedback'),
      decoration: BoxDecoration(
        color: const Color(0xEA171B20),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_image case final data?) ...[
            ClipRRect(
              key: const Key('seek-preview'),
              borderRadius: BorderRadius.circular(8),
              child: AppImage(
                key: ValueKey(widget.targetMs),
                source: AppImageSource.memory(data),
                width: height * aspect,
                height: height,
                fit: BoxFit.contain,
                fallback: const SizedBox.shrink(),
                loading: const SizedBox.shrink(),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      timeLabel(widget.targetMs),
                      key: const Key('seek-target'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${diff < 0 ? '−' : '+'}${timeLabel(diff.abs())}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
