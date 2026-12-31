import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Optional, local-only recording layout. Never return free-form file text.
/// Stop after 512 headers, 32 KiB of reads or 600 ms, skipping packet bodies.
Future<String> inspectRecordingHeaders(String path) async {
  try {
    return await Isolate.run(
      () => _inspect(path),
    ).timeout(const Duration(seconds: 2), onTimeout: () => 'timeout');
  } on Object {
    return 'unavailable';
  }
}

String _inspect(String path) {
  final timer = Stopwatch()..start();
  final file = File(path);
  final stat = file.statSync();
  if (stat.type != FileSystemEntityType.file) return 'unavailable';
  final handle = file.openSync();
  final counts = <String, int>{};
  final details = <String>[];
  var left = 512;
  String? stop;
  const groups = {
    'moov',
    'trak',
    'mdia',
    'minf',
    'stbl',
    'edts',
    'moof',
    'traf',
    'mvex',
  };
  const known = {
    'ftyp',
    'mdat',
    'sidx',
    'mfra',
    'mvhd',
    'stss',
    'stts',
    'ctts',
    'stsz',
    'stco',
    'co64',
    'elst',
    'trun',
    'tfdt',
    'tfhd',
    'hdlr',
    'trex',
  };
  void scan(int offset, int end, int depth) {
    while (offset < end && stop == null) {
      if (left-- <= 0 || timer.elapsedMilliseconds >= 600) {
        stop = 'partial';
        return;
      }
      if (end - offset < 8) {
        stop = 'shortHeader@$offset';
        return;
      }
      handle.setPositionSync(offset);
      final raw = handle.readSync((end - offset).clamp(8, 64));
      if (raw.length < 8) {
        stop = 'shortRead';
        return;
      }
      final b = ByteData.sublistView(raw);
      final name = String.fromCharCodes(raw, 4, 8);
      if (offset == 0 &&
          !const {
            'ftyp',
            'moov',
            'mdat',
            'moof',
            'styp',
            'free',
            'wide',
            'skip',
            'sidx',
          }.contains(name)) {
        stop = b.getUint32(0) == 0x1a45dfa3 ? 'EBML' : 'other';
        return;
      }
      var len = b.getUint32(0);
      var header = 8;
      if (len == 1) {
        if (raw.length < 16) {
          stop = 'shortExtendedHeader';
          return;
        }
        header = 16;
        len = b.getUint64(8);
      } else if (len == 0) {
        len = end - offset;
      }
      if (len < header || len > end - offset) {
        stop = 'badSize@$offset';
        return;
      }
      if (groups.contains(name) || known.contains(name)) {
        final count = counts[name] = (counts[name] ?? 0) + 1;
        bool fits(int n) => len >= header + n && raw.length >= header + n;
        if (details.length < 18 && count <= 2) {
          if (name == 'moov') details.add('moov@$offset+$len');
          if (name == 'hdlr' && fits(12)) {
            final kind = switch (b.getUint32(header + 8)) {
              0x76696465 => 'video',
              0x736f756e => 'audio',
              _ => 'other',
            };
            details.add('track=$kind');
          }
          if (const {
                'stss',
                'stts',
                'ctts',
                'stco',
                'co64',
                'elst',
                'trun',
              }.contains(name) &&
              fits(8)) {
            details.add('$name=${b.getUint32(header + 4)}');
          }
          if (name == 'stsz' && fits(12)) {
            details.add('samples=${b.getUint32(header + 8)}');
          }
          if ((name == 'tfhd' || name == 'trun') && fits(4)) {
            details.add(
              '${name}Flags=0x${(b.getUint32(header) & 0xffffff).toRadixString(16)}',
            );
          }
        }
        if (groups.contains(name) &&
            depth < 6 &&
            (name != 'moof' || count <= 2)) {
          scan(offset + header, offset + len, depth + 1);
        }
      }
      offset += len;
    }
  }

  try {
    scan(0, stat.size, 0);
    final after = file.statSync();
    if (after.size != stat.size || after.modified != stat.modified) {
      return 'changed';
    }
    return [
      stop ?? 'ok',
      'size=${stat.size}',
      for (final name in [
        'ftyp',
        'moov',
        'mvex',
        'mdat',
        'sidx',
        'moof',
        'mfra',
        'trak',
      ])
        if (counts.containsKey(name)) '$name:${counts[name]}',
      ...details,
    ].join(' ');
  } finally {
    handle.closeSync();
  }
}
