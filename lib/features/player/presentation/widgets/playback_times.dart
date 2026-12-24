import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';
import 'time_entry.dart';

Future<void> sleepTools(BuildContext context, PlayerSession player) async {
  final duration = await showTools<Duration>(
    context,
    context.strings.sleep,
    (_) => _TimerEditor(player),
  );
  if (duration != null && player.active) {
    player.setSleep(duration == Duration.zero ? null : duration);
  }
}

final class _TimerEditor extends StatefulWidget {
  const _TimerEditor(this.player);
  final PlayerSession player;
  @override
  State<_TimerEditor> createState() => _TimerEditorState();
}

final class _TimerEditorState extends State<_TimerEditor> {
  final _custom = TextEditingController();
  int? _preset = 30;
  bool _invalid = false;
  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _start() {
    final value = _preset ?? int.tryParse(_custom.text);
    if (value == null || value < 1 || value > 720) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, Duration(minutes: value));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final player = widget.player;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: player,
            builder: (context, child) => Text(
              player.deadline == null
                  ? s.sleepHelp
                  : s.sleepRemaining(timeLabel(player.secondsLeft * 1000)),
              style: const TextStyle(color: AppColors.secondaryText),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minutes in [5, 15, 30, 45, 60, 90])
                ChoiceChip(
                  label: Text(s.minutes(minutes.toString())),
                  selected: minutes == _preset,
                  showCheckmark: false,
                  onSelected: (_) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() {
                      _custom.clear();
                      _preset = minutes;
                      _invalid = false;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            key: const Key('sleep-minutes'),
            controller: _custom,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            label: s.customMinutes,
            hint: '1–720',
            leading: const Icon(LucideIcons.timer),
            onChanged: (_) => setState(() {
              _preset = null;
              _invalid = false;
            }),
            onSubmitted: (_) => _start(),
            errorText: _invalid ? s.minutesRange : null,
          ),
          const SizedBox(height: 18),
          AppButton.primary(label: s.sleepStart, onPressed: _start),
          if (player.deadline != null) ...[
            const SizedBox(height: 8),
            AppButton.outline(
              label: s.sleepCancel,
              onPressed: () => Navigator.pop(context, Duration.zero),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> sectionTools(BuildContext context, PlayerSession player) async {
  if (!player.canSeek || player.durationMs < RepeatSection.minimumMs) return;
  final serial = player.generation;
  final restore = player.intended;
  if (restore) player.pause();
  final pause = player.pauseRevision;
  final result = await showTools<RepeatSection>(
    context,
    context.strings.abRepeat,
    (_) => _RangeEditor(
      duration: player.durationMs,
      position: player.positionMs,
      initial: player.section,
      pending: player.pendingMark,
    ),
  );
  if (!player.active || serial != player.generation) return;
  final canPlay =
      pause == player.pauseRevision && !player.failed && !player.stopped;
  if (result != null) {
    player.setSection(result.length == 0 ? null : result, autoplay: canPlay);
  }
  if (canPlay && restore && !player.intended) {
    player.feed.play();
  }
}

final class _RangeEditor extends StatefulWidget {
  const _RangeEditor({
    required this.duration,
    required this.position,
    required this.initial,
    required this.pending,
  });
  final SectionMark? pending;
  final int duration;
  final int position;
  final RepeatSection? initial;
  @override
  State<_RangeEditor> createState() => _RangeEditorState();
}

final class _RangeEditorState extends State<_RangeEditor> {
  late int start;
  late int end;
  static const gap = RepeatSection.minimumMs;
  @override
  void initState() {
    super.initState();
    start =
        widget.initial?.startMs ??
        widget.position.clamp(0, widget.duration - gap);
    end = widget.initial?.endMs ?? math.min(widget.duration, start + 10000);
    if (widget.pending case final mark?) {
      if (mark.point == SectionPoint.a) {
        start = mark.ms.clamp(0, widget.duration - gap);
        end = widget.position.clamp(start + gap, widget.duration);
      } else {
        end = mark.ms.clamp(gap, widget.duration);
        start = widget.position.clamp(0, end - gap);
      }
    }
  }

  void _mark(bool first, int value) => setState(() {
    if (first) {
      start = value.clamp(0, widget.duration - gap);
      end = math.max(end, start + gap);
    } else {
      end = value.clamp(gap, widget.duration);
      start = math.min(start, end - gap);
    }
  });

  Future<void> _enterTime(bool first) async {
    final s = context.strings;
    final value = await editTime(
      context,
      title: first ? s.abStart : s.abEnd,
      action: s.applyTime,
      initial: first ? start : end,
      minimum: first ? 0 : gap,
      maximum: first ? widget.duration - gap : widget.duration,
    );
    if (value != null && mounted) _mark(first, value);
  }

  Widget _time(bool first) {
    final s = context.strings;
    final value = first ? start : end;
    final label = first ? s.abStart : s.abEnd;
    final marker = first ? 'A' : 'B';
    final btn = first ? s.abOne : s.abTwo;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Semantics(
            label: label,
            child: Text(
              marker,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 5),
          ActionIcon(
            LucideIcons.minus,
            '${s.decrease} $label',
            () => _mark(first, value - 500),
            size: 18,
          ),
          Expanded(
            child: Material(
              color: AppColors.raised,
              borderRadius: BorderRadius.circular(9),
              child: InkWell(
                key: Key(first ? 'adjust-start' : 'adjust-end'),
                borderRadius: BorderRadius.circular(9),
                onTap: () => _enterTime(first),
                child: Semantics(
                  label: '$label, ${s.abAdjust}',
                  button: true,
                  child: SizedBox(
                    height: 46,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            preciseTimeLabel(value),
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                              fontWeight: FontWeight.w600,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          ActionIcon(
            LucideIcons.plus,
            '${s.increase} $label',
            () => _mark(first, value + 500),
            size: 18,
          ),
          ActionIcon(
            LucideIcons.locateFixed,
            btn,
            () => _mark(first, widget.position),
            size: 19,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.abHelp,
            style: const TextStyle(color: AppColors.secondaryText),
          ),
          const SizedBox(height: 14),
          _time(true),
          const SizedBox(height: 8),
          _time(false),
          const SizedBox(height: 6),
          RangeSlider(
            key: const Key('repeat-range'),
            values: RangeValues(start.toDouble(), end.toDouble()),
            max: widget.duration.toDouble(),
            semanticFormatterCallback: (v) =>
                timeLabel(v.round(), tenths: true),
            onChanged: (v) {
              if (v.start.round() != start) {
                _mark(true, math.min(end - gap, v.start.round()));
              } else {
                _mark(false, math.max(start + gap, v.end.round()));
              }
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(timeLabel(0)),
                ),
              ),
              Text(
                preciseTimeLabel(end - start),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(timeLabel(widget.duration)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AppButton.primary(
            label: s.abPlay,
            icon: LucideIcons.repeat,
            onPressed: () => Navigator.pop(context, RepeatSection(start, end)),
          ),
          if (widget.initial != null || widget.pending != null) ...[
            const SizedBox(height: 8),
            AppButton.outline(
              label: s.abRemove,
              onPressed: () =>
                  Navigator.pop(context, const RepeatSection(0, 0)),
            ),
          ],
        ],
      ),
    );
  }
}
