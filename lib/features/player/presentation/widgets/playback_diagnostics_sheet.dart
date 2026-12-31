import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../player_session.dart';

Future<void> showPlaybackDiagnostics(
  BuildContext context,
  PlaybackDiagnostics report,
) => showTools<void>(
  context,
  context.strings.playbackDiagnostics,
  (_) => _ReportView(report),
);

/// The clipboard receives exactly the frozen text shown here. Playback can
/// advance, fail or switch queue entries without replacing it in the background.
final class _ReportView extends StatefulWidget {
  const _ReportView(this.report);
  final PlaybackDiagnostics report;

  @override
  State<_ReportView> createState() => _ReportViewState();
}

final class _ReportViewState extends State<_ReportView> {
  late String _text;
  bool _reading = true;
  bool _copied = false;
  bool _copying = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _text = widget.report.snapshot('pending');
    unawaited(_read());
  }

  Future<String> _installedVersion() async {
    try {
      final app = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 1),
      );
      return '${app.version}+${app.buildNumber}';
    } on Object {
      // A version lookup failure must not prevent copying the playback error.
      return 'unknown';
    }
  }

  Future<void> _read() async {
    final (headers, version) = await (
      widget.report.headers(),
      _installedVersion(),
    ).wait;
    if (!mounted) return;
    setState(() {
      if (widget.report.current) {
        _text = widget.report.snapshot(headers, version: version);
      }
      _reading = false;
      _copied = _failed = false;
    });
  }

  Future<void> _copy() async {
    if (_copying || _reading) return;
    setState(() => _copying = true);
    var copied = false;
    try {
      await Clipboard.setData(ClipboardData(text: _text));
      copied = true;
    } on Object {
      // SelectableText remains available if the OS declined the write.
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      _copied = copied;
      _failed = !copied;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final busy = _reading || _copying;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AppButton.primary(
                  key: const Key('copy-playback-report'),
                  label: _copied ? s.reportCopied : s.copyPlaybackReport,
                  icon: _copied ? LucideIcons.check : LucideIcons.copy,
                  isLoading: busy,
                  onPressed: busy ? null : _copy,
                ),
              ),
              const SizedBox(width: 8),
              ActionIcon(
                LucideIcons.refreshCw,
                s.refreshPlaybackReport,
                busy || !widget.report.current
                    ? null
                    : () {
                        setState(() => _reading = true);
                        unawaited(_read());
                      },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _failed ? s.reportCopyFailed : s.reportPrivacy,
            style: TextStyle(
              fontSize: 13,
              color: _failed ? AppColors.warning : AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: (MediaQuery.sizeOf(context).height * .42).clamp(
              155.0,
              420.0,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: AppColors.canvas,
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.all(14),
              child: SelectableText(
                _text,
                key: const Key('playback-report-text'),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  height: 1.45,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
