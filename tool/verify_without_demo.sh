#!/bin/bash
# Verify removability without modifying this working tree. Run from its root.
set -eu
origin=$PWD
work=$(mktemp -d "${TMPDIR:-/tmp}/luma-product.XXXXXXXX")
# The disposable product and its build caches belong to this invocation.
trap 'cd "$origin" && rm -rf -- "$work"' EXIT
echo "$work"
mkdir -p "$work/luma_player" "$work/flutter_native_video_player"
rsync -a --exclude demo --exclude .dart_tool --exclude .gradle --exclude build --exclude Pods --exclude .symlinks --exclude ephemeral --exclude local.properties --exclude Generated.xcconfig --exclude flutter_export_environment.sh --exclude xcuserdata .fvmrc pubspec.yaml pubspec.lock analysis_options.yaml android ios lib assets config test l10n.yaml "$work/luma_player/"
rsync -a --exclude .dart_tool --exclude .gradle --exclude build --exclude .symlinks --exclude example ../flutter_native_video_player/{lib,packages,pubspec.yaml,android,ios} "$work/flutter_native_video_player/"
cd "$work/luma_player"
fvm flutter pub get
fvm flutter gen-l10n
fvm dart run build_runner build
fvm flutter analyze --no-pub
fvm flutter test --no-pub -r expanded
fvm flutter build apk --debug --no-pub --target-platform android-arm64 --dart-define-from-file=config/app.json
