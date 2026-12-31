# Test Luma

Use a dedicated **Android emulator or iOS simulator**. The device scripts reject physical targets. They work on one explicitly specified virtual device at a time and change the watch history, preferences and test media of that installation. Do not point a test at a personal library.

## Local checks

### Android playback diagnostics

Playback diagnostics are included in normal builds. The report reads the installed app version and build number when the sheet opens. Verify that the first line matches the installed APK, including after an upgrade.

Open the affected video. Try dragging the timeline, swiping on the picture or tapping A and B. Open **⋯ → Playback diagnostics → Copy report**. For a resume problem, close the player and reopen the same video before copying. On a playback failure, use **Playback diagnostics** directly on the error screen.

The report captures the current selection only. It includes device model, codec, file size, structural header counts, native error and seek-table decisions, recent playback clocks, and resume and seek targets. It excludes video names, paths, identifiers, raw media, exception messages and captions. The header check runs only when the panel opens and reads at most 32 KiB. **Refresh** takes a new snapshot. Only the copy button writes to the clipboard. The app does not upload reports.

The Android-only `integration_test/playback_diagnostics_test.dart` checks clipboard equality and selection isolation on a dedicated emulator. Use an English test library with three 40-second H.264/AAC clips. Name the normal MP4 `Normal.mp4`, the fragmented MP4 with one keyframe per second `Rebuilt.mp4`, and the single-keyframe variant `NoSeek.mp4`. For both fragmented clips, use FFmpeg `-movflags +frag_keyframe+empty_moov+default_base_moof+skip_trailer`. After installing the debug app and granting library access, run the test on the targeted emulator.

```sh
fvm flutter test --no-uninstall --no-pub --dart-define-from-file=config/app.json -d "$EMULATOR" integration_test/playback_diagnostics_test.dart
```

### Standard checks

Run the setup in the [README](../README.md) from the app directory. Keep the sibling plugin checkout in place.

```sh
fvm flutter analyze --no-pub
fvm flutter test --no-pub
(cd android && ./gradlew :app:lintDebug)
python3 -B -m unittest discover -s tool -p 'test_*.py'
bash tool/verify_without_demo.sh
```

The final command creates a temporary workspace with the same relative plugin paths and no development gallery. It checks route generation, static analysis, unit and widget tests and an Android ARM64 debug build. It does not modify your app tree.

## Prepare dedicated test devices

Use FFmpeg with H.264, HEVC and AAC encoders to create the ten named library movies. The default generator uses test patterns and quiet tones. `--ffmpeg` accepts a local executable path. An optional `--sources` directory of numbered movies can replace the test patterns. No files from `build/qa-media` are bundled in Luma.

```sh
python3 -B tool/create_test_videos.py
```

On a booted ARM64 Android emulator, verify its serial and install the product once. To check the system permission dialog manually, launch the app before granting access. The automated journeys require full access to the seeded library.

```sh
EMULATOR=emulator-5580
test "$(adb -s "$EMULATOR" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 || exit 1
fvm flutter build apk --debug --no-pub --target-platform android-arm64 --dart-define-from-file=config/app.json
adb -s "$EMULATOR" install -r -t build/app/outputs/flutter-apk/app-debug.apk
adb -s "$EMULATOR" shell pm grant dev.nativevideo.luma android.permission.READ_MEDIA_VIDEO
python3 -B tool/seed_test_videos.py "$EMULATOR"
```

On a fresh Android emulator, open a test video once and dismiss Android’s full-screen tip if it appears. The system overlay can take focus and pause playback until you dismiss it. The staging script creates the private documents directory on a clean installation.

This grant command is for API 33 and newer. Older versions use the read-only external storage permission.

For iOS, set `SIMULATOR_UDID` to a booted iOS simulator from `xcrun simctl list devices booted`. Use the default local simulator signing. Add the media only once in a fresh simulator, since Photos can create duplicates.

```sh
fvm flutter build ios --debug --simulator --no-pub --dart-define-from-file=config/app.json
xcrun simctl install "$SIMULATOR_UDID" build/ios/iphonesimulator/Runner.app
xcrun simctl privacy "$SIMULATOR_UDID" grant photos dev.nativevideo.luma
python3 -B tool/seed_test_videos.py "$SIMULATOR_UDID"
```

## Swift playback control tests

After the standard simulator build, run the native tests on that same simulator. They exercise the display owner and UIKit slider dispatch with test controls. The iOS simulator cannot verify a real phone panel or audio output.

```sh
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" \
  -parallel-testing-enabled NO -only-testing:RunnerTests
```

## Run real app journeys

Use the seeded device ID as `TARGET`. The following example uses the emulator. For the simulator use `TARGET="$SIMULATOR_UDID"`. Keep the device language in English for the text finders. Wait until the OS has indexed all ten movies.

```sh
TARGET="$EMULATOR"
for suite in player_flow live_controls gestures queue_safety
do
  fvm flutter test --no-uninstall --no-pub --dart-define-from-file=config/app.json \
    -d "$TARGET" -r expanded "integration_test/${suite}_test.dart" || exit 1
done
python3 -B tool/check_reopen.py "$TARGET"
python3 -B tool/check_reopen.py "$TARGET" --long-video
python3 -B tool/check_reopen.py "$EMULATOR" --unindexed
python3 -B tool/check_startup.py "$TARGET"
python3 -B tool/check_system_modes.py "$TARGET"
# Optional on the API 36 emulator, with the pinned debug Gradle layout
python3 -B tool/check_system_modes.py "$EMULATOR" --verify-notification-icon
```

- `player_flow` checks library sorting, layout, search, metadata, timeline, volume, the controls menu, queue, stop, SQLite progress, resume and clearing.
- `live_controls` checks both swipe directions, actual native level readback, screen lock, the volume slider’s independence, brightness restoration, live marking across the auto-hide delay, two loop wraps, paused marking, clearing and swipes in landscape with controls hidden. On iOS simulators with fixed brightness and no adjustable output volume, both swipe directions must report unavailable and preserve playback. A fixed readback cannot count as an applied change.
- `gestures` checks immediate consecutive center taps, picture taps, rapid five-tap runs, accessibility and touch activation of Fill screen, both hold zones, five temporary speeds, the bottom-right badge before and after rotation, locking and unlocking speed, release, swiping across the center button, two-pointer zoom and pan, screen lock, rotation, sleep, timestamp entry and two A–B wraps.
- `queue_safety` injects a unique broken file and a private copy, exercises rapid Next and Previous and verifies that removing the private copy leaves the source unchanged.
- `check_reopen.py` supplies a real generated MP4 to the Files import path at the picker boundary. It verifies audio and subtitle selection, then launches the app again to prove the persisted resume position and preferences. It uses `../flutter_native_video_player/example/assets/controls.mp4`. The optional `--long-video` run creates a 2 h 2 min 6 s H.264 movie with FFmpeg, seeks near the end, issues four rapid seeks, checks that the first tap selects each prefilled time component, enters 1:02:03.500 through the UI and relaunches. It checks selected positions without waiting two hours. Both runs save mute and a repeat mode, verify them after a cold launch, unmute from the sheet and confirm Play list once on a different video. Supply `--ffmpeg` for an explicit executable path.
- `check_startup.py` creates a separate 2:02:06 moving H.264 pattern at 1280 × 720 with 24 frames per second, AAC audio and six-second keyframe spacing. It uses the real player route and the same 420-pixel tile cache as the library. The first run warms the app. Seven opens from the beginning alternate with seven saved positions 1:02:03.500 through 1:26:03.500. Each must show the requested scene on its first attempt and advance on the original file. `native` measures the controller start to its first reported frame. `texture` measures the route push to the first observed Flutter texture widget. Both use milliseconds. Supply `--ffmpeg` to select the executable. This command exercises the installed source version. The [recorded comparison](startup.csv) alternated four startup paths in a temporary copy of the test app.
- `check_system_modes.py` tests real system PiP availability, brightness restoration, audio while hidden, timer expiry and foreground restoration. It saves two screenshots when PiP opens. On iOS it temporarily brings the simulator's Settings app forward. A declined PiP request must leave playback usable.

Run `check_reopen.py` with `--unindexed` to repeat the long-video check with a local fragmented MP4 missing its segment index and final seek trailer. The Android player must open the original, seek near the end, accept rapid changes and restore the saved time in a new process.

## HEVC movie regression

Use the original [1720 × 720 Tears of Steel sample](https://www.libde265.org/hevc-bitstreams/tos-1720x720-cfg01.mkv). Keep the file outside the bundled assets. The default location is `../flutter_native_video_player/build/movie-fixtures/tos-1720x720-cfg01.mkv`. The test accepts only the 96,222,521-byte sample with SHA-256 `39dc4b2d93724977a9f3b98bf93b5acca34af88bd4d8ed3ecd2b05eed4a49bb9`. Put FFmpeg on PATH or set `FFMPEG` to the executable.

```sh
python3 -B tool/check_movie.py "$TARGET"
python3 -B tool/check_movie.py "$TARGET" --full --interrupt
```

The script stages a verified test fixture in the app container. It supplies a file at the picker boundary and runs the production import, scan, search and playback path. It checks one native player, 1720 × 720 output, uncached startup, selected sound, all 20 subtitle tracks and an English cue. Four playing seeks, forward and backward timeline taps after the paused display goes idle, a precise paused seek and six rapid requests that supersede a forward seek exercise random access. All five paused seeks require a new picture before checking the matching scene. These include taps at 9:07.548 and 5:11.713 that fall between video frames. The host checks nine screen captures against the source. Four capture playback just after pausing and five capture seeks while paused. The test compares both brightness and chroma so a color error with correct brightness still fails. It measures controller start to first picture, title tap to Flutter texture and title tap to five frames separately. The checks require a live movie stream, bounded read-ahead, a stopped worker after Back, a new stream on resume, the saved timestamp and no cached movie. A full-file preparation stage fails the check.

Only after the playback checks, the test reads the same byte source into an isolated verification file for the host. Before transfer, the test rereads nine scattered ranges and checks byte equality with the sequential stream. It removes the file after transfer. The production player never opens this file. The host compares audio energy in five 12-second windows with at most 60 ms offset against the original audio reference. Silent or truncated output fails.

Use `--full` to check the whole movie for rebuffers, clock stalls, missing frame reports, simultaneous players and lost audio selection. The host also compares SHA-256 hashes of all decoded YUV frames. The interval between frame counter updates includes the native reporting period of about 250 ms and cannot measure individual frame presentation times. Use `--interrupt` to disable software video conversion, send Luma to the background after five frames and verify that pending reads are revoked before a fresh stream resumes. It also checks Back during another stream and playback of the next original. You can use either flag on its own. Omit both flags to measure opening and seeking without the interruption or full-length run. The test report and screenshots stay under `build`. These checks do not measure speaker output or HDR display accuracy.

On a seeded Android emulator with the regular debug entry point installed, run the following before integration tests or after reinstalling the normal app.

```sh
python3 -B tool/check_open_with.py "$EMULATOR"
python3 -B tool/check_open_with.py "$EMULATOR" --restart
```

This starts Luma with a read grant for a uniquely named temporary MediaStore copy, switches the existing player to a MediaStore file URI, and verifies decoder release and Back navigation. With `--restart` it first opens the MKV as a document, verifies the private input against the original SHA-256, stops Luma and reopens it from the video collection. The old scoped input must be gone, with no prepared movie workspace. The new session must have an HEVC decoder and an active 48 kHz stereo mixer track in the Luma process. Back also has to release the temporary document. The script removes only the matching test copy. Both scripts accept `--file` for a different local path to the same sample.

## Check formats

Once the synthetic matrix below exists, the following focused checks combine nine controls with five additional Matroska files. Three reuse the H.264 and HEVC pictures with AC-3 and E-AC-3 sound. The other two check 15 and 120 fps FFV1 inputs for changes in duration or cadence. The second run permits audio preparation while disabling lower-resolution video. The temporary inputs are removed after each run.

```sh
python3 -B tool/check_movie_audio.py "$TARGET"
python3 -B tool/check_movie_audio.py "$TARGET" --disable-encode
```

Use the [plugin fixture instructions](https://github.com/FridaySteven/flutter_native_video_player/blob/c5e21fef0591244bbca333dd65a4254c9d0d5262/example/README.md#generate-synthetic-media) to generate the 80-file bench set. Use only the generated files. Keep the footage in the plugin's ignored build directory.

```sh
(cd ../flutter_native_video_player && python3 -B tool/generate_fixtures.py --matrix)
python3 -B tool/check_formats.py "$TARGET"
python3 -B tool/check_formats.py "$TARGET" --only bench-avc-720.mp4 bench-vp9-1080.webm bench-ffv1.mkv
python3 -B tool/check_formats.py "$TARGET" --disable-encode --only bench-avc-mkv.mkv bench-ffv1.mkv bench-avc-720.mp4
```

The host validates every input's SHA-256, stages an isolated set in the test app, and runs the real library and player. The test records the terminal state before automatic queue advancement. After a visible rejection it presses Next. On completion it returns to the seeded library and opens an original. A normal teardown removes the run's temporary copies and progress. For an interrupted Android file transfer only, `--resume-staging luma-lab-…` verifies and continues the named directory.

Each completed matrix writes `build/<target>-luma-lab-<run>.csv`. Examine **result**, **outcome** and **missed** together. The test verifies that the queue works and all files have a result. A completed test does not imply every input met the smoothness thresholds. The [results guide](verification.md) defines those thresholds.

For the [movie measurements](movie-playback.csv), pass a unique label and the CSV printed by each complete run. The movie report requires exactly one player for each file that played and at most one for a rejection. It leaves the earlier feed comparison intact.

```sh
python3 -B tool/report.py --movie --run 'Android emulator' "$ANDROID_CSV" --run 'iOS simulator' "$IOS_CSV"
```

To update the earlier offline comparison, omit the movie flag. The report checks the inputs against the generated manifest and recalculates each classification. It writes `docs/playback.csv` and the data block in `docs/index.html`.

```sh
python3 -B tool/report.py --run 'Android emulator' "$ANDROID_CSV" --run 'iOS simulator' "$IOS_CSV"
```

After integration tests, rebuild and reinstall the normal product entry point using the commands above, without adding the fixtures again. Integration tests use their own entry points.
