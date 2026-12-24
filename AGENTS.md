# Luma
Use Flutter 3.44.9 through FVM. The two product routes are the library and player.
Use the local plugin from ../flutter_native_video_player for playback. Keep video UI in Flutter.
Keep discovery and progress local. Never modify a source video. Keep development examples under lib/demo only.
Use feature folders for plain domain models, data adapters and presentation. Keep shared controls in lib/core/widgets.
Run codegraph init -y . on fresh checkouts, codegraph query <symbol> for navigation, and codegraph sync . after edits.
Run fvm flutter pub get, fvm flutter gen-l10n and fvm dart run build_runner build after config or route changes.
Run fvm flutter analyze --no-pub and fvm flutter test --no-pub.
Only run device tests on an explicit Android emulator or iOS simulator ID. Use the test setup in README.md.
Use --dart-define-from-file=config/app.json for both lib/main.dart and the separate lib/demo/main_demo.dart.
No physical phones, signing, publishing, Git commits or pushes without explicit authorization.
