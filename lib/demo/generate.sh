#!/bin/sh
# Regenerate only the removable gallery. Run from the project root.
set -eu
work=build/gallery_l10n
mkdir -p "$work/lib/l10n" lib/demo/l10n
cp lib/l10n/*.arb "$work/lib/l10n/"
python3 - <<'PY'
from pathlib import Path
import json
for p in Path('build/gallery_l10n/lib/l10n').glob('*.arb'):
    values = json.loads(p.read_text())
    values.update(json.loads((Path('lib/demo/arb') / p.name).read_text()))
    p.write_text(json.dumps(values, ensure_ascii=False, indent=2))
PY
cp .fvmrc "$work/"
printf 'name: gallery_labels\nenvironment:\n  sdk: ^3.12.2\nflutter:\n  generate: true\n' > "$work/pubspec.yaml"
sed 's/app_localizations/demo_localizations/g; s,lib/app/localization/generated,lib/generated,' l10n.yaml > "$work/l10n.yaml"
printf '\noutput-class: DemoLocalizations\n' >> "$work/l10n.yaml"
(cd "$work" && fvm flutter gen-l10n)
cp "$work"/lib/generated/*.dart lib/demo/l10n/
