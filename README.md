# Luma

Luma is a local video player for Android and iOS. Open the app to browse your library, then tap a video to play it. There are **two screens**. Search, playback options, the queue and time editors open in place.

[Screen previews and interactive results](docs/index.html) · [Verification notes](docs/verification.md) · [Test instructions](docs/testing.md) · [Project structure](docs/project.md)

## Download for Android

[**Download Luma 1.0.3 APK**](https://github.com/FridaySteven/luma_player/releases/download/v1.0.3/Luma-1.0.3-release.apk) · [Release notes](https://github.com/FridaySteven/luma_player/releases/tag/v1.0.3) · [SHA-256](releases/Luma-1.0.3-release.apk.sha256)

The signed APK supports Android 7.0 (API 24) and later on ARM64, ARMv7 and x86-64. The same [APK](releases/Luma-1.0.3-release.apk) is checked into this repository. It uses the original HEVC picture and decodes AC-3 audio on demand for [compatible MKV files](docs/verification.md#on-demand-playback).

<img src="docs/screens/android-list.png" alt="Luma video library on Android" width="235"> <img src="docs/screens/iphone-grid.png" alt="Luma video grid on iPhone" width="235"> <img src="docs/screens/iphone-player.png" alt="Video player controls on iPhone" width="235">

## Your library

- Grant access to videos in MediaStore or Photos. If you give limited access, tap **Only selected videos are visible** to change the selection. You can also use **Import from Files** without granting library access.
- Switch between list and grid. Each video shows its title, extension, thumbnail and duration when available. A new badge marks unwatched videos added in the past seven days. On older versions of iOS, the capture date is used when the date added is unavailable.
- Search by name or extension. Sort by newest first, title, length or last played. Pull to refresh. A library change also triggers a refresh.
- **Continue watching** opens the most recently watched unfinished video. Each partially watched video has its own progress bar. Use its **⋯** menu to start from the beginning, clear its progress or see details.
- The queue follows the search results and order you had when you opened the video. Changing the library in the background does not move the current item.
- Importing from Files creates an independent copy in Luma's private Movies folder. A folder on the thumbnail marks an imported copy. Importing two videos with the same name keeps both. **Remove imported copy** requires confirmation. Luma never edits or removes a gallery original. Removing the app may remove its private copies and watch history.

## Watching

| To do this | Use this control |
| --- | --- |
| Show or hide controls | Tap the picture. Controls fade after three seconds during playback. They stay visible while you are placing a second loop mark. |
| Play, pause or restart | Tap the center button or the matching button below the timeline. |
| Jump by five seconds | Double-tap the left half to go back or the right half to go forward. |
| Seek by dragging | Swipe horizontally on the picture. A full swipe covers up to two minutes. Drag or tap the timeline for the whole video. A preview appears when supported. |
| Enter a time | Tap the time display or open **⋯ → Go to time**. Tap a field once to replace its value or again to position the cursor. Seconds accept up to three decimal places. |
| Fast-forward temporarily | Hold either side for 2× speed. Look for the badge in the bottom-right corner. Release to restore the previous speed and play or pause state. |
| Change speed | Tap the speed label for presets from 0.25× to 3×. |
| Zoom and pan | Pinch with two fingers to zoom up to 5×. Move both fingers together to reposition. Tap the zoom chip to reset. |
| Fill or fit the view | Toggle **Fill screen** in **⋯**. Filling may crop the picture. |
| Rotate or lock orientation | The fullscreen button switches portrait and landscape. Use **Lock orientation** to pin the current view, or turn it off to follow the device again. |
| Prevent accidental taps | Tap the padlock. Tap the picture to reveal the unlock button. Playback can continue while locked. |
| Adjust brightness | Swipe up or down on the **left half** of the picture. Brightness resets on leaving the player, switching to another app or entering picture in picture. |
| Adjust media volume | Swipe up or down on the **right half**. This changes the current device media output, including after leaving the player. A fixed output may decline volume changes. |
| Mute or change player volume | Tap the speaker, or open **⋯** for Luma’s own volume slider. Luma remembers mute and unmute across videos and app launches. Swiping on the right changes only device volume. |
| Change video | Use Previous, Next or **⋯ → Play queue**. With repeat off, playback advances and stops at the last item. |
| Repeat | Tap the repeat icon for **Play list once**, **Repeat one** or **Repeat all**. Luma remembers your choice. Repeat all wraps around at either end. |
| Stop | **⋯ → Stop** releases playback and cancels the timer. Play starts at zero. Returning from the library can still resume the saved position. |
| Audio and captions | **⋯ → Audio & subtitles** lists supported embedded tracks. Choose **Off** to hide text subtitles. |
| Picture in picture | Tap the small-window button in the top bar. The OS decides whether to open PiP. If unavailable, the current video remains usable. |
| Listen in the background | While playing with sound, enable **⋯ → Background audio**. Leave the app to keep listening to that video. Pause, mute or switching videos ends the opt-in. |
| Sleep timer | Choose **⋯ → Sleep timer**. Use a preset or enter 1–720 minutes. The deadline follows the queue and pauses playback when it expires. |
| Loop while watching | Tap **A** beside the speed to mark the start. Keep watching and tap **B** at least half a second later to loop. The marks appear on the timeline. While paused, placing a mark keeps playback paused. |
| Move or clear a mark | Tap the same letter again to move a single mark. Tap the **×** by a pending mark or **A–B ×** beside the speed to clear a loop. Changing videos also clears it. Your saved mode returns when you clear A–B or switch videos. |
| Fine-tune the interval | Tap **⋯ → A–B repeat**. The editor picks up an existing mark. Adjust the slider or enter precise times. |

While a video opens, Luma can reuse its library cover until the first frame arrives. It opens a partially watched video directly at the saved time.

The timeline and A–B controls use the media clock. Actual seek precision depends on the file and decoder. Luma saves positions to SQLite on first picture and at periodic checkpoints, seeks, pauses, navigation, backgrounding and completion. A completed video starts over when you open it again.

## Run the app

Keep the two sibling folders `luma_player` and `flutter_native_video_player` together. The app resolves the core plugin and its optional local compatibility adapter by relative path. Use FVM with Flutter **3.44.9**, Java 17 for Android and Xcode with Swift Package Manager for the iOS simulator. The Android minimum is API 24 and the iOS minimum is 15.0.

Clone both repositories into the same parent directory. The commands below select the [player revision used by Luma 1.0.3](https://github.com/FridaySteven/flutter_native_video_player/tree/2900caaf36263577ae7cabc24b05aaefcdd4c77b).

```sh
git clone https://github.com/FridaySteven/flutter_native_video_player.git
git -C flutter_native_video_player checkout --detach 2900caaf36263577ae7cabc24b05aaefcdd4c77b
git clone https://github.com/FridaySteven/luma_player.git
cd luma_player
fvm install
```

From `luma_player` run the following commands.

```sh
(cd ../flutter_native_video_player && fvm flutter pub get)
(cd ../flutter_native_video_player/packages/feed_video_compat && fvm flutter pub get)
fvm flutter pub get
fvm flutter gen-l10n
sh lib/demo/generate.sh
fvm dart run build_runner build
```

Start one explicitly targeted virtual device. Substitute your running Android emulator serial or set `SIMULATOR_UDID` to the booted iOS simulator UUID.

```sh
fvm flutter run --no-pub --dart-define-from-file=config/app.json -d emulator-5580
fvm flutter run --no-pub --dart-define-from-file=config/app.json -d "$SIMULATOR_UDID"
```

The app identifier is `dev.nativevideo.luma`. The local debug builds have no distribution signing or store configuration. English, Indonesian and Chinese labels are included. The app follows the device locale when supported.

### Release details

The Android 1.0.3 APK uses `lib/main.dart`, `config/app.json`, version code 4 and compressed native libraries. The build passes `--build-name 1.0.3 --build-number 4` to Flutter. Signing keys are kept outside the repository.

The compatibility adapter uses [FFmpegKit for Flutter 2.5.2](https://pub.dev/packages/ffmpeg_kit_flutter_new_full/versions/2.5.2) and [FFmpeg](https://ffmpeg.org/). See the [adapter source](https://github.com/FridaySteven/flutter_native_video_player/tree/2900caaf36263577ae7cabc24b05aaefcdd4c77b/packages/feed_video_compat), [FFmpegKit source](https://github.com/sk3llo/ffmpeg_kit_flutter/tree/full) and [third-party notices](licenses).

### Local debug builds

The verified build outputs in this workspace are `build/virtual/Luma-arm64-debug.apk` and `build/virtual/Luma-simulator.app`. The APK targets Android ARM64. The iOS bundle runs in Simulator. Neither is a store build. These generated files live under `build` and can be recreated after a clean.

```sh
fvm flutter build apk --debug --no-pub --target-platform android-arm64 --split-per-abi --dart-define-from-file=config/app.json
fvm flutter build ios --simulator --debug --no-pub --dart-define-from-file=config/app.json
```

Flutter writes the split APK at `build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk` and the simulator bundle at `build/ios/iphonesimulator/Runner.app`. Keep the split APK for a fresh virtual device. Its Android version code differs from a normal debug run, so use the regular build in the [integration test setup](docs/testing.md).

## What happens to a difficult video

Luma uses the local native player package, with Kotlin and Media3 on Android and Swift and AVFoundation on iOS. It tries the original file first. No backend is required. Photos can offer **Download and play** for an iCloud-only asset. Neighbor preloading never requests that download.

For an MKV from another Android app, select **Open with → Luma**. Luma reads the granted video, preferring a directly accessible MediaStore file and otherwise using a private temporary copy. It does not request access to the whole gallery for that action. Luma releases a temporary document when you leave playback. If the app is killed, it reclaims that document on the next launch. To keep an independent import, use **Add → Files**. On iOS, choose the MKV in Files through Luma’s importer.

Movie mode uses one native player. If the system rejects a local movie, the separate `feed_video_compat` package first checks for a seekable stream. Eligible legacy HEVC Matroska files with AC-3 surround sound can play from the source with on-demand stereo PCM and embedded text subtitles. Luma keeps these sessions in memory and reopens the original at the saved position. See the [streaming limits](https://github.com/FridaySteven/flutter_native_video_player/blob/2900caaf36263577ae7cabc24b05aaefcdd4c77b/packages/feed_video_compat/README.md#on-demand-matroska-playback).

For other incompatible movies the adapter can prepare a temporary copy on the device. Luma displays progress during preparation. Back, Stop, or switching videos cancels preparation. To speed up a quick reopen, Luma can retain one successfully played temporary copy up to 256 MiB for five minutes. Memory pressure clears it, and a changed source invalidates it. At launch, Luma checks for temporary outputs left by an interrupted process. A file lock protects copies still in use.

* **Repackaged video** keeps the compressed picture and normalizes malformed HEVC levels when needed. On-demand playback uses stereo PCM. Completed copies use AAC with Matroska on Android and MP4 on iOS. Supported text subtitles are retained.
* **Lower-resolution copy** uses local software decoding followed by a smaller MPEG-4 encode, up to 854 pixels on the long edge and 30 fps. This consumes time and battery. Turn it off in **⋯ → Software video fallback** to keep only the original-resolution options. The choice survives a relaunch. Videos marked as PQ or HLG HDR skip this conversion because it can distort their colors.
* The compatibility budget allows inputs up to 16 GiB, six hours and 4,096 × 2,304 pixels by area, subject to free space, memory and temperature. Native playback of larger originals is independent of these preparation limits. A rejected file leaves the library and player navigation available.

See the [movie playback measurements](docs/movie-playback.csv) and [verification limits](docs/verification.md).
