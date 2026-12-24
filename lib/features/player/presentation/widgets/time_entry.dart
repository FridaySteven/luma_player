import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';

Future<void> jumpToTime(BuildContext context, PlayerSession player) async {
  if (!player.canSeek) return;
  final generation = player.generation;
  final range = player.section;
  final result = await editTime(
    context,
    title: context.strings.jumpTo,
    action: context.strings.jump,
    initial: player.positionMs,
    minimum: range?.startMs ?? 0,
    maximum: range == null ? player.durationMs : range.endMs - 1,
  );
  if (result != null && player.active && generation == player.generation) {
    player.seek(result);
  }
}

/// Numeric fields work on a phone keypad without requiring a colon key.
Future<int?> editTime(
  BuildContext context, {
  required String title,
  required String action,
  required int initial,
  required int minimum,
  required int maximum,
}) => showTools<int>(
  context,
  title,
  (_) => _TimeInput(
    initial: initial.clamp(minimum, maximum),
    minimum: minimum,
    maximum: maximum,
    action: action,
  ),
);

final class _TimeInput extends StatefulWidget {
  const _TimeInput({
    required this.initial,
    required this.minimum,
    required this.maximum,
    required this.action,
  });
  final int initial;
  final int minimum;
  final int maximum;
  final String action;
  @override
  State<_TimeInput> createState() => _TimeInputState();
}

final class _TimeInputState extends State<_TimeInput> {
  late final TextEditingController _hours;
  late final TextEditingController _minutes;
  late final TextEditingController _seconds;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    final clock = Duration(milliseconds: widget.initial);
    _hours = TextEditingController(text: clock.inHours.toString());
    _minutes = TextEditingController(
      text: (clock.inMinutes % 60).toString().padLeft(2, '0'),
    );
    _seconds = TextEditingController(
      text: preciseTimeLabel(widget.initial).split(':').last,
    );
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _apply() {
    final result = parseClock(_hours.text, _minutes.text, _seconds.text);
    if (result == null || result < widget.minimum || result > widget.maximum) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, result);
  }

  Widget _input(
    String key,
    String label,
    TextEditingController controller, {
    bool last = false,
  }) {
    // An entire prefilled component can be at its digit limit. Select once
    // when entering the field, then allow normal caret and handle gestures.
    return Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (focused) {
          controller.selection = TextSelection(
            baseOffset: 0,
            extentOffset: controller.text.length,
          );
        }
      },
      child: AppTextField(
        key: Key('time-$key'),
        controller: controller,
        label: label,
        keyboardType: TextInputType.numberWithOptions(decimal: last),
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _apply() : null,
        onChanged: (_) {
          if (_invalid) {
            setState(() => _invalid = false);
          }
        },
        inputFormatters: [
          if (!last) FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(
            last
                ? 6
                : key == 'hours'
                ? 6
                : 2,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final fields = [
      if (widget.maximum >= Duration.millisecondsPerHour)
        _input('hours', s.hours, _hours),
      _input('minutes', s.minuteUnits, _minutes),
      _input('seconds', s.secondUnits, _seconds, last: true),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${preciseTimeLabel(widget.minimum)}  –  ${preciseTimeLabel(widget.maximum)}',
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, box) {
              final stack =
                  box.maxWidth <
                  fields.length *
                      (108 +
                          (MediaQuery.textScalerOf(context).scale(14) - 14) *
                              6);
              return stack
                  ? Column(spacing: 12, children: fields)
                  : Row(
                      spacing: 10,
                      children: [
                        for (final field in fields) Expanded(child: field),
                      ],
                    );
            },
          ),
          if (_invalid) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                s.timeInvalid,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppButton.primary(
            label: widget.action,
            onPressed: _apply,
            key: const Key('time-apply'),
          ),
        ],
      ),
    );
  }
}
