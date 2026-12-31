# Luma verification

[Open the screen gallery and filterable results](index.html) · [Movie measurements](movie-playback.csv) · [Earlier feed measurements](playback.csv) · [Repeat the checks](testing.md)

## Android 1.0.9

[Download the signed APK](../releases/Luma-1.0.9-release.apk) or verify it with the [SHA-256 checksum](../releases/Luma-1.0.9-release.apk.sha256). Build 11 uses the [matching player revision](https://github.com/FridaySteven/flutter_native_video_player/commit/c5e21fef0591244bbca333dd65a4254c9d0d5262). The APK passed v2 and v3 signature verification, ZIP integrity checks, and 16 KiB alignment checks for the APK and its 64-bit libraries. It uses the same certificate and permissions as 1.0.8.

Both ARM64 emulators upgraded from the signed 1.0.8 build without losing the app identity or video permission. The installed APK matched the signed file on both emulators. Tests used generated media and original-resolution playback.

- Android 11 (API 30) reopened a 720p HEVC/AAC recording at its saved position of 01:09.112. The first frame matched the bookmark, the player rebuilt 104 seek points and a swipe displayed a new frame. **Copy report** confirmed the installed version as `1.0.9+11`.
- Android 16 (API 36, 16 KiB pages) showed matching previews during a portrait swipe on a fragmented MP4 and a landscape timeline drag on a Matroska file. The preview and the resulting picture showed the same embedded video timestamps, 00:18.033 and 00:20.700 respectively. The temporary 2× speed strip stayed at the bottom right.
- On the Android 11 emulator, the system AVC decoder timed out during an extended pause on a separate generated MP4. Luma reopened the original stream and completed the seek. The Android 16 MP4 run completed without a decoder error. Emulator behavior may differ from phone hardware.

## Android 1.0.8

The signed [universal APK](https://github.com/FridaySteven/luma_player/releases/download/v1.0.8/Luma-1.0.8-release.apk) uses version code 10 and [this player revision](https://github.com/FridaySteven/flutter_native_video_player/commit/12d9b4d86c73097291e4fc959d390c544a183179). The APK passed v2 and v3 signature checks, ZIP integrity checks and 16 KiB alignment checks for the APK and 64-bit libraries. The [SHA-256 checksum](https://github.com/FridaySteven/luma_player/releases/download/v1.0.8/Luma-1.0.8-release.apk.sha256) identifies the tested file.

Both in-place upgrades retained the app identity, video permission and bookmark. The installed APK matched the signed build byte for byte.

| Android ARM64 emulator | Previous version | Test video | Saved position | First frame |
| --- | --- | --- | --- | --- |
| Android 11, API 30 | 1.0.8-diagnostic, build 9 | 720p HEVC/AAC fragmented MP4 | 01:09.112 | 01:09.112 |
| Android 16, API 36, 16 KiB pages | 1.0.4, build 5 | H.264/AAC MP4 | 00:04.365 | 00:04.365 |

The generated HEVC recording had 104 fragments, no seek table and video frame timing stored in `trex`. Android rebuilt 104 seek points, played the original tracks, and rendered a new frame after both a timeline drag and a horizontal swipe. The source checksum stayed unchanged. The first run dropped ten frames while a second emulator was active. A cold restart with one emulator restored the same bookmark and rendered 332 frames with zero drops over the observed 11 seconds. These measurements do not predict playback speed on a phone.

The release displayed the installed version in **Playback diagnostics**. On Android 16, an integration test compared the displayed report with the clipboard for five cases covering linear playback, a missed resume, rebuilt and native indexes, and a rejected file. The single-keyframe fixture kept seeking disabled. The corrupt fixture reported a playback failure. Neither case counted as a successful seek.

## Android 1.0.4

The signed [Luma 1.0.4 APK](https://github.com/FridaySteven/luma_player/releases/download/v1.0.4/Luma-1.0.4-release.apk) uses version code 5. It passed APK signature v2 and v3 verification, 16 KiB alignment checks and an in-place upgrade from 1.0.3 on an API 36 Android emulator. The upgrade retained the app identity and video permission. The [checksum](https://github.com/FridaySteven/luma_player/releases/download/v1.0.4/Luma-1.0.4-release.apk.sha256) identifies the exact file.

Release checks covered 4K60 Matroska playback and seeking, a 4K transport stream, WMV on-demand conversion, a mislabeled MP4 and a padded H.264 picture with edge markers. The player package documents its separate [Android and iOS checks](https://github.com/FridaySteven/flutter_native_video_player/blob/5d5766fe6a3df5472b218f8e00d85cf510c7c70c/docs/local-movies.md) and [80-file results](https://github.com/FridaySteven/flutter_native_video_player/blob/5d5766fe6a3df5472b218f8e00d85cf510c7c70c/docs/local-movies.csv). Devices and decoder capabilities vary. These checks used virtual devices.

The earlier measurements below used local debug builds on named Android emulators and iOS simulators.

## HEVC Matroska movie

The [original Tears of Steel MKV](https://www.libde265.org/hevc-bitstreams/tos-1720x720-cfg01.mkv) is 96,222,521 bytes, 12 minutes 14 seconds long, with 1720 × 720 HEVC at 24 fps, 5.1 AC-3 and 20 subtitle tracks. Its SHA-256 is `39dc4b2d93724977a9f3b98bf93b5acca34af88bd4d8ed3ecd2b05eed4a49bb9`. The sample stays outside app assets. [Repeat these checks](testing.md#hevc-movie-regression).

### On-demand playback

Both final debug builds played this file through the Luma import, search and player routes with software video conversion disabled. The native player first rejected the original. The adapter then exposed a seekable virtual MP4, preserving the 1720 × 720 HEVC pictures, decoding 5.1 AC-3 to 48 kHz stereo PCM in small groups and retaining 20 subtitle tracks. It created no playback file or replay copy.

| Virtual device | Selection to native frame | Tap to texture | Tap to five frames | Uncached resume | Playing seeks | Paused seeks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Android API 36, two cores | 762 ms | 994 ms | 1,084 ms | 684 ms | 364–500 ms | 323–678 ms |
| iOS 27.2 | 699 ms | 820 ms | 1,084 ms | 328 ms | 165–166 ms | 278–333 ms |

These are individual `--full --interrupt` runs, starting with an imported file and no prepared movie. Times exclude importing the file and launching the app. The texture measurement ends at the first Flutter texture observed by the test. The five-frame measurement is comparable to the earlier first-open measurement below. A separate iOS run without concurrent playback reached its native frame at 467 ms and texture at 554 ms. Timing varies with simulator load.

At the first texture Android had received 655,360 bytes of the virtual movie and decoded 49 audio packets. iOS had received 1,115,536 bytes and decoded 97 packets. Building the in-memory seek index can read most of the MKV. No full video or audio conversion precedes playback. No additional audio packets were decoded during the 950 ms paused observation.

| Virtual device | Elapsed | Frames | Drops | Clock stalls | Rebuffers | Longest gap between picture reports |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Android API 36 | 734.840 s | 17,617 | 2 | 0 | 0 | 361 ms |
| iOS 27.2 | 734.689 s | 17,618 | 1 | 0 | 0 | 322 ms |

- The complete runs started at zero after the seek checks. Both used one player and retained unmuted audio. Native frame reports are periodic. The measurements cannot resolve individual display intervals.
- Four playing seeks per platform recorded zero drops in the observation windows. All five paused targets, including 547,548 → 311,713 ms, displayed the correct scene. Across 18 captures the largest mean luma error was 2.08 and chroma error was 3.66. Six rapid seeks settled on the final request. Selecting English showed a cue.
- After playback the test exported the active byte stream solely for verification. Nine scattered ranges on each device exactly matched the sequential bytes. The complete decoded YUV 4:2:0 sequence from each device matched the original SHA-256 `ef1afd133210eb8e9abc185cf74dbe1120455ee07eb45d48feb75831ce1826f8`. All five 12-second audio windows per platform had a correlation of 1.000 to three decimals and zero offset at 20 ms resolution. The emulator reported an active unmuted 48 kHz stereo mixer track with zero underruns at 60, 360, 660 and 720 seconds. These checks cannot establish physical speaker output.
- Background release revoked pending reads. Foreground recovery and reopening at 2:23 used fresh streams. Back closed the stream immediately and a library original played next. Android Open with passed cold start, process restart, scoped input cleanup, switching to AVC and Back without a prepared movie.
- The 14-file audio matrix passed on each platform with software conversion on and off. With it on, Android played six originals, three repackaged files and five lower-cost encodes. iOS played five originals, five repackaged files and four encodes. With it off the corresponding five and four unsupported files were safely rejected. Rejections do not count as playback.
- Each platform passed the plugin’s 22 feed, control and recovery checks and Luma’s queue, library, gesture and live control journeys. Android’s reverse-frame check needed an unchanged rerun after one stale-color capture during concurrent tests. Local verification also passed 220 Flutter tests, 39 Python checks, 14 Kotlin tests, 19 plugin XCTests, eight app XCTests and the two-process lease check.

### Earlier whole-file preparation

Both devices played a **repackaged copy**. The adapter repaired the HEVC level, kept the video at source resolution and converted the audio to 48 kHz stereo AAC. Android used Matroska and Media3. iOS used MP4 and AVPlayer. The original was untouched. Neither run used a lower-resolution encode.

| Device | First open | Cached reopen | Playing seeks | Rendered | Drops | Stalls | Rebuffers | Longest gap between picture reports |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Android 36, 2 cores, 2.5 GiB | 13.80 s | 546 ms | 263–399 ms | 17,617 | 2 | 0 | 0 | 430 ms |
| iOS 27.2 | 10.38 s | 166 ms | 91–118 ms | 17,614 | 5 | 0 | 0 | 268 ms |

- First open measures from tapping the imported title to five reported video frames. It includes local preparation. Reopening the same file used the verified copy, resumed near 2:23 and required one attempt. These two measurements come from uninterrupted runs. The cache is temporary and has a size limit.
- Two additional Android opens took 22.62 and 16.32 seconds. Both missed the post-seek frame cadence target at 0:22 with eight and seven dropped frames respectively over a 2.55-second observation. The limit is four. Their other three playing seeks, paused seeks, audio and color checks passed. Two instrumented repeats and two repeats with instrumentation removed passed all four seeks with zero drops, with no changes to the decoder or test thresholds. The second regular repeat took 13.60 seconds to open and 473 ms to reopen. Timing varies with emulator conditions.
- During the iOS Files check, an early build moved the clock to 5:11.713 but left the 9:07.548 scene visible. The fixed build showed the correct picture when approaching 5:11.713 from 9:07.548 and 4:18.394. The time editor showed the exact requested position. Playback then resumed and saved an advancing position. The iOS library showed a placeholder for this imported MKV because its native thumbnail reader could not open it.
- The other columns come from separate runs with software video conversion disabled. The test interrupted audio preparation, returned to the foreground, checked random access and then played the full movie. It also checked Back during a new preparation, cleanup under memory pressure and opening another original.
- The player sought to 0:22, 6:07, 10:35 and 2:23 while playing. Each timing ends when playback reports a new frame and a position near the target. The test waited for the display clock to go idle before tapping 9:07.500, 5:11.500, 9:07.548 and 5:11.713 on the paused timeline, then seeking to 4:18. It required a new picture and a matching screen capture after each. Six requests 28 ms apart cancelled a pending jump. The test waited through the recovery deadline and checked the final position again. Both devices listed all 20 subtitle tracks and displayed an English cue after seeking.
- Only one native player was active throughout playback. The audio track remained selected and unmuted. The test sampled the media clock and observed native frame reports, normally around 250 ms apart. Clock stalls and gaps between picture reports have a 1.7 s threshold. Counters cover the interval from the first playing report after the restart until the end. Android counts renderer output and drops. iOS counts pictures sent to Flutter and infers skips from timestamps.
- The host decoded each device's output and the source to raw YUV 4:2:0. The entire decoded picture sequence had the same SHA-256 on all three files, `ef1afd133210eb8e9abc185cf74dbe1120455ee07eb45d48feb75831ce1826f8`. Nine screen captures per device checked for decoder color errors after seeking. Maximum mean luma and chroma errors were 2.08 and 3.66 across those captures. The respective limits were 13 and 10 on an 8-bit scale.
- Decoded audio energy was compared in 20 ms intervals across five 12-second windows. The lowest correlation was 0.981 and the largest timing offset was 20 ms. This checks audio content and timing in the prepared files. It cannot establish physical speaker output, uniform display pacing or performance on a phone.

Android also reported an active, unmuted 48 kHz stereo AudioTrack for Luma. AudioFlinger reported zero underruns for that track at the beginning, near the middle and in the final minute. No fatal app or codec service signal appeared in the emulator logs during this run. The emulator request was 2 GiB of memory. The system image raised that setting to 2,560 MiB at boot.

### Closing the app during preparation or playback

The normal iOS simulator app was stopped while playing the imported movie. Its process released the file lock and the next launch reclaimed the 70,406,006-byte prepared copy. Stopping the app at 38% preparation left a 29,360,172-byte partial copy that the next launch also reclaimed. The source and private import both retained the original SHA-256. The integration test checks that a live or idle replay copy survives the same sweep and memory pressure removes the entire idle workspace.

On Android, the *Open with* restart check initially left a 96,222,521-byte copy in Luma's private document cache. After the fix, the next launch removed both the abandoned input and the prepared movie. It reopened the MKV with HEVC and AAC, switched to an H.264 MP4 in the same process, and released the player and its document on Back. A pre-existing file outside the new naming scheme stayed untouched. The same sequence passed with Luma's gallery permissions temporarily revoked. The app used only the URI read grant and the test restored the previous virtual permissions.

### Additional Android emulators

The shorter movie regression passed on both 16 KiB ARM64 emulators. Each test checked the nine scenes, five audio windows, selected subtitle text, rapid seeks and a cached reopen. With four cores on API 36, first open took 14.18 seconds and cached reopen took 481 ms. An additional interruption run recovered after Android's first-use full-screen tip was dismissed. Its timing includes waiting for that system prompt and is excluded from the startup measurement. On API 37 with two cores, first open took 13.90 seconds and cached reopen took 532 ms. Neither configuration needed a lower-resolution video copy.

## Movie-mode format checks

[Verified per-file measurements](movie-playback.csv) cover the same 80 generated files in each complete run. Only clips that meet all timing, frame-count, size, aspect, selected-audio, stall and retry checks contribute to the first three counts. The app caps a software copy at the source rate or 30 fps, whichever is lower. Luma never reported more than one player. Each run confirmed that another library original still opened at the end of the queue.

| Virtual device | Original | Repackaged | Software copy | Below target | Rejected |
| --- | ---: | ---: | ---: | ---: | ---: |
| Android 36 - 2 cores - 4 KiB | 58 | 2 | 15 | 0 | 5 |
| iOS 27.2 | 46 | 5 | 28 | 0 | 1 |
| iOS 27.2 - earlier run | 44 | 5 | 28 | 2 | 1 |

The earlier iOS pass missed the cadence, stall and elapsed-time checks for H.264 8K and H.264 120 fps. Both played from the original on an isolated repeat and the next complete run. HDR VP9 could not play natively on this simulator. PQ and HLG are excluded from reduced-resolution video conversion to avoid delivering incorrect colors.

The Android emulator played H.264 and HEVC at 4K 30 fps from the originals. Both 4K 60 fps tests used a stream copy at 3840 × 2160, with 144 frames rendered and zero reported drops in each. The simulator used the four originals. Android rejected 8K H.264, 8K HEVC and three 10-bit HEVC HDR samples (1080p PQ, 2160p PQ and HLG). Neither queue stuck on a rejected item. No app or media codec service death appeared in the Android crash log.

For the regular H.264/AAC and HEVC/Opus Matroska samples, Android played both originals and iOS repackaged both. The FFV1 Matroska sample needed software conversion on both platforms. The file extension alone does not determine the playback path.

### Targeted Matroska checks

Each platform ran a 14-file queue twice. The three H.264 or HEVC inputs with AC-3 or E-AC-3 retained full-resolution video and played with AAC in both settings. With software video conversion disabled, Android played six originals and three repackaged movies. It rejected three FFV1 samples, Theora and 10-bit HEVC SDR. The iOS simulator played five originals and five repackaged movies and rejected the same three FFV1 samples and Theora. With software conversion enabled all 14 met the playback checks on both devices. The five Android and four iOS cases that previously failed used software copies. A 15 fps FFV1 sample retained its 15 fps rate. A 120 fps sample played at 30 fps with its original duration.

## Movie build and regression checks

* Both platforms passed all 22 plugin integration tests for feed playback, controls and recovery, plus nine Luma runs for the queue, gestures, live controls, reopening, a long movie and system playback modes. A damaged item allowed Next and 18 rapid Next and Previous taps ended on the requested movie with one player. The long test checked precise entry of 1:02:03.500 and resuming a 2:02:06 movie.
* Picture in picture worked on the Android emulator. The iPhone simulator declined the request and playback remained usable. Background audio and timer expiry passed on both.
* Flutter analysis passed in the plugin, optional adapter and app. The Flutter suites passed 78 core tests, 21 adapter tests, 10 example tests and 104 Luma tests. Host checks passed 20 plugin and 18 app tests. The two-process Dart lease check preserved an active movie, then reclaimed it after process exit. All 14 Kotlin tests and both iOS XCTest suites (19 plugin and 8 app tests) passed.
* Android lint reported no errors. It flagged pinned build tools and recommended counting reclaimable storage. The player and Luma check the space already free and reserve 192 MiB. They do not ask Android to evict other apps’ cached files. The existing FFmpeg plugin still emits a Kotlin Gradle Plugin migration warning. Xcode warned about main-thread audio session changes during the background audio mixing test.
* The APK passed signature and ZIP alignment checks. All 14 ARM64 libraries had 16 KiB-aligned load segments. The APK contained no video assets. The installed APK on both 16 KiB emulators matched the saved ARM64 debug build (SHA-256 `9ef98e972b647052642fb91fc2a6a7c045c922f80e82d7fa6be21e3b0aec5612`). The normal app passed *Open with*, forced restart, HEVC to H.264 switching, and Back on both. API 37 ran with the emulator’s unrelated ultra-wideband feature disabled. The normal iOS simulator app opened the seeded library after the integration runs.
* A separate copy of the app without the demo gallery regenerated its routes, passed analysis and all 104 Flutter tests, and built the Android ARM64 debug APK.

## Earlier short-clip measurements

The table and comparison gallery below used the earlier short-clip adapter. Luma now uses the [movie policy](../README.md#what-happens-to-a-difficult-video) for local files. [Repeat the movie regression](testing.md#hevc-movie-regression) to exercise a full-length file.

Each row represents a complete run of the same 80 generated local files in the app. The first three columns count **only** files that met every playback check. **Below target** means playback ended but missed at least one check. **Rejected** means the clip did not play.

| Virtual device and run | Original | Repackaged | Smaller copy | Below target | Rejected |
| --- | ---: | ---: | ---: | ---: | ---: |
| Android 36 · 4 cores · 16 KiB | 58 | 0 | 20 | 0 | 2 |
| Android 36 · 2 cores · 4 KiB | 58 | 0 | 20 | 0 | 2 |
| Android 37 · 2 cores · 16 KiB | 57 | 0 | 21 | 0 | 2 |
| iPhone 18 Pro · iOS 27.2 | 46 | 4 | 30 | 0 | 0 |
| iPad Pro · iPadOS 27.2 | 46 | 4 | 30 | 0 | 0 |
| Android API 36 · concurrent build | 57 | 0 | 20 | 1 | 2 |

- **Original** means native playback from the input file. H.264 and H.265 were both exercised, including 4K and 8K. The iPhone and iPad simulators rendered all 72 frames of each 8K sample. All three Android configurations played the 4K 30 fps H.264 and HEVC originals, used smaller copies for their 4K 60 fps counterparts and rejected both 8K samples. Both Apple simulators played these four 4K samples directly.
- **Repackaged** means the app prepared a local MP4 without re-encoding the video. **Smaller copy** means the local adapter re-encoded the video at 30 fps with a maximum long edge of 854 pixels. It can lose resolution, dynamic range or extra tracks.
- These historical runs tried the original first and limited preparation to 64 MiB, 45 seconds and 4,096 × 2,304 pixels by area. The [plugin performance experiments](https://github.com/FridaySteven/flutter_native_video_player/blob/2900caaf36263577ae7cabc24b05aaefcdd4c77b/docs/playback-results.md) separately cover larger lab budgets.
- The four-core Android test with a concurrent build rendered 58 of 72 frames of `bench-vp9-1080.webm`, missing the cadence requirement. This run is retained. All three isolated Android runs rendered all 72 frames of that original. These observations do not establish which factor caused the earlier miss.
- The route for `bench-vp8-2160.webm` accounts for the difference between the isolated Android runs. API 36 used the VP8 original. API 37 used a smaller copy. Both paths rendered 72 frames.
- For a rejected clip the test required a visible error, stopped playback and a working Next action. Every complete run ended by leaving the test queue and opening an original library movie again. No run needed to restart the app to move past a bad file.

### Time to first picture

The values below are medians in milliseconds from the player controller, grouped by route, including local preparation where needed. They exclude opening the Files picker, Photos downloads and library enumeration. A dash means there were no results on that route. The last column is the highest observed native player count for a single session.

| Virtual device and run | Original | Repackaged | Smaller copy | Peak players |
| --- | ---: | ---: | ---: | ---: |
| Android 36 · 4 cores · 16 KiB | 85 | — | 375.5 | 2 |
| Android 36 · 2 cores · 4 KiB | 102.5 | — | 398 | 1 |
| Android 37 · 2 cores · 16 KiB | 69 | — | 364 | 1 |
| iPhone 18 Pro · iOS 27.2 | 48 | 134 | 318.5 | 1 |
| iPad Pro · iPadOS 27.2 | 44 | 148.5 | 299 | 1 |
| Android API 36 · concurrent build | 91.5 | — | 392.5 | 2 |

A median does not describe each individual start. The AV1 4K WebM sample required a smaller copy. Its first picture took 3,060 ms and 3,174 ms on the four-core and two-core API 36 emulators, 3,077 ms on API 37, 2,956 ms on iPhone and 3,132 ms on iPad. The queue sends at most the current file and two neighbors to the controller. The test enforces the three-item window and two-player ceiling. See the [controller checks](https://github.com/FridaySteven/flutter_native_video_player/blob/2900caaf36263577ae7cabc24b05aaefcdd4c77b/docs/controller-tests.md) for the separate feed swipe, warm decoder and memory measurements.

### What was measured

- The input set includes 12 container extensions and 14 video codecs, including AVC, HEVC, AV1, VP8, VP9, ProRes and MPEG-4 Part 2. It covers 144p through 8K, 15–120 fps, SDR, HDR metadata, 10-bit input, portrait, square, wide and odd sizes, several audio codecs and silent movies. Most files are 2.4 seconds long. This is a set of representative combinations.
- The host verifies the fixture hashes, stages isolated copies and opens the real app. The test observes the terminal state before automatic advancement. It verifies at least three rendered frames for a completed clip and identifies whether the player used a prepared file. The report builder checks the source metadata and hashes against the manifest, requires each file once per run and recalculates its classification.
- A passing file reached its natural end. Its dimensions and aspect ratio matched the expected route, audio selection matched the source, there were no reported stalls after motion began, and the measured first-frame-to-end time was within 15% plus 120 ms of the intended duration. Originals needed one attempt. The frame count had to reach 90% of the target cadence, capped at 60 fps for the minimum. The upper bound is the expected source frame count or 30 fps plus one frame for a new encode.
- This measures frame counts and reported playback state. It cannot establish speaker output, full HDR fidelity, uniform frame pacing, thermal sustainability, device codec limits or stability on a user's phone. Time to prepare a compatibility copy can be several seconds. No claim of universal smooth playback follows from a successful queue test.

## Controls and library

### Opening longer videos

Luma can display a cover already loaded for the current video revision. Opening the player no longer asks the OS to extract a second still. The first open skips a redundant cancellation while changes and retries still invalidate old work. A saved timestamp travels directly to the player with mute, looping and play intent. The cover may stay visible until the first real frame is available.

In separate Android runs the same code gave different timings. To compare under similar conditions, each device ran 24 rounds with four startup paths in a rotating order. The paths used the original logic, a cached cover, the cover plus a direct initial position, and both changes with the redundant first cancellation removed. The comparison used temporary test sources. There is no benchmark switch in the product.

The [startup check](../integration_test/startup_test.dart) uses a generated 2:02:06 H.264 import with AAC audio. The 1280 × 720 file has 24 frames per second and a keyframe every six seconds. Each path ran 12 times from the beginning and 12 times at saved positions between 1:02:03.500 and 1:46:03.500, excluding warm-up. Each run required one player, the original file, the requested scene on the first attempt and advancing playback.

**Median milliseconds, original → updated**

| Virtual device | Open | Controller to first frame | Route to texture | Route to reported motion |
| --- | --- | ---: | ---: | ---: |
| Android, two cores | From start | 235.5 → 173.5 | 300 → 235.5 | 552 → 324 |
| Android, two cores | Saved scene | 300.5 → 300.5 | 380 → 361 | 609.5 → 589.5 |
| iPhone simulator | From start | 57.5 → 58 | 91.5 → 91 | 286.5 → 281.5 |
| iPhone simulator | Saved scene | 154.5 → 157 | 187 → 194 | 529 → 534.5 |

[All 192 measured opens](startup.csv) include the trial order and first reported position. The controller measures from selection to a usable video frame. The route timings include Flutter navigation and setup. The texture column measures when the test first sees the Flutter texture widget. The motion column waits for a playing event with at least two rendered frames and a progressing media clock. Native reports are periodic, so this last column may lag actual motion.

All 192 first reported positions matched the requested timestamp. On the two-core Android emulator, Flutter had a texture sooner in 10 of 12 paired starts from zero and 8 of 12 resumes. The median native first-frame time on resume was unchanged. On the iPhone simulator, route times were close on fresh starts and the updated median on resume was 7 ms longer. There was no clear iOS speed gain. These debug builds used virtual hardware and a local import. Real device decoding, cloud retrieval, edited Photos assets, provider-only file copies and compatibility preparation can all affect the wait.

### Saved settings and fast-forward

On Android and iPhone, separate app launches restored mute with Repeat one and Repeat all. Unmuting from the sheet and choosing Play list once carried over to a different video. The Flutter tests cover rapid preference changes, failed writes and clearing A–B without overwriting the saved playback mode. Holding either side puts the 2× badge in the bottom-right safe area on [Android](screens/android-fast-forward.png) and [iPhone](screens/iphone-fast-forward.png). The Android emulator and both iPhone and iPad simulators passed the placement check in portrait and landscape. Releasing restores the previous speed and play or pause state.

### Live marks and screen gestures

The updated controls ran on two Android API 36 emulators, the iPhone 18 Pro simulator and the iPad Pro simulator. The smaller Android guest reported two cores, 2,532,116 KiB of memory and 4 KiB pages. The larger guest used four cores and 16 KiB pages. The codec and resolution table above records the earlier playback runs.

- A [vertical swipe on the left](screens/android-level-light.png) changes player brightness. A [vertical swipe on the right](screens/android-level-volume.png) changes the device’s media volume. One Android API 36 emulator run measured 40% → 75% → 40% brightness and 33% → 67% → 33% media volume. The playhead and Luma gain stayed put while paused. Screen lock blocked both gestures. Brightness returned to the original setting after leaving playback, entering PiP and backgrounding the app.
- The [A button](screens/android-mark-a.png) stayed beside speed after rotation. More than three seconds after A, B was still available. [The repeating section](screens/android-mark-b.png) showed both flags. The native iOS test checked that after two quick seeks, the selected output returned 900 ms and the old selection returned no position. The device tests measured both marks against a direct native clock read, saw the playing timeline wrap twice, and cleared the section. They also covered invalid gaps, B first, paused playback, horizontal seek, multi-touch and volume or brightness swipes with the controls hidden.
- The iOS simulators reported a fixed display level of 50% and no adjustable system media volume. Both directions had to show an unavailable message and preserve the player. Seven Swift tests exercise brightness ownership and slider events with test controls. They cannot establish the brightness of an actual panel or the sound level on a physical route.
- Six layout cases included a 320 × 300 player and enlarged English, Indonesian and Chinese text. At 375 × 300 the original extra toolbar row covered the center button. Speed and the two markers now move up beside the timeline on short, narrow windows. The checks measure the tap targets and timeline flags and exercise every mark action.
- A brief buffer after tapping Play could remove the center button before a second quick tap. The player now keeps it mounted over an existing frame. A widget test forces the transition and the device gesture test taps twice in quick succession.

### Navigation and playback

- The app opened real MediaStore and Photos collections. The tests covered title order, search, duration, list and grid modes, progress and a queue based on filtered order. With access denied the library offered a file import. The Android selected-access test showed just the two permitted videos.
- In Android Files, selecting an existing test movie changed the library count from 10 to 11. A folder marker identified the imported copy. That copy played. Confirming its removal restored the original 10 entries. The automation also verified a private file import through the picker result and checked that the source bytes were unchanged.
- The transport and gesture tests covered both play buttons, stop and restart, repeat one, repeat all, automatic end behavior, previous and next, mute, volume, speed, both 2× hold zones, ±5-second double taps, swipe and timeline seeks, two-finger zoom and reposition, rotation, orientation and touch locks, sleep cancellation and expiry, and two A–B wraps. The rapid-switch test ended on the correct output after 18 fast commands.
- A two-language fixture verified the second audio track, Spanish and English text cues and turning captions off. Relaunching the app restored layout, sorting and a saved 6.2-second watch point. On the two-core Android emulators the first measured moving frame after the cold launch was at 6.337 s for API 36 and 6.422 s for API 37. It was at 6.533 s on iPhone and 6.390 s on iPad. The player resumes before the harness samples that frame.
- A separate 2:02:06 H.264 movie exercised seeking near the end, four rapid jumps and entering 1:02:03.500 in the clock editor while paused. After a cold start with that position saved, the first measured moving frame was at 1:02:03.555 on Android API 36, 1:02:03.540 on API 37, 1:02:03.787 on iPhone and 1:02:03.565 on iPad. These were point checks across a two-hour timeline.
- The Android app and iPad simulator opened a system PiP window and returned to advancing playback. The iPhone simulator reported PiP unavailable. The app displayed a message and kept playing in the foreground. The Android background service used the Luma notification icon.
- The iPhone accessibility inspector exposed the time button, Sleep timer, A–B repeat, Stop and each named switch. On this simulator it sometimes returned an empty target list after tapping a switch even with controls visible. Relaunching restored the inspector. Separate Android, iPhone and iPad tests enabled Flutter semantics, toggled Fill screen through an accessibility action and through touch, then checked that the time and center controls remained actionable. Physical VoiceOver and TalkBack use remains unverified.
- Background audio is opt-in for the current video. The tests moved the app into the background, returned, waited for a fresh native frame and checked the media clock. Pausing turned off background audio. A separate 2.5-second timer was tested while the app was away and the next playing frame was checked after resume. The test uses a short deadline to exercise the same timer as the minute-based controls. The time under test included 4.98 seconds hidden on Android API 36, 4.54 seconds on API 37, 5.39 seconds on iPhone and 5.71 seconds on iPad. A position snapshot can predate the OS pause callback, so the measured media delta can include part of the transition. These checks do not time physical audio output.

### Fixes confirmed during testing

- A provider could end an import early without throwing. The regression test initially saved two bytes out of four as a successful import. The importer now compares the completed byte count with the expected length in the app cache. A partial transfer leaves no library row and preserves the original and a same-name copy.
- The prefilled clock fields could open with the cursor at their character limit. On Android and iOS the first tap now selects the whole component for immediate replacement. Tapping in the same field again still lets the user place the caret. In the packaged APK on API 37 a single tap and two typed digits replaced `05.396` with `12`. Seeking showed the paused frame at 00:12.
- A missed pause when switching captions exposed a conflict between center taps and the double-tap recognizer. A regression test first reproduced the delay. The center control now receives its own taps on release. Both side jumps and dragging across the button still work.
- Metadata probes for imported movies run separately from Android gallery access. A test kept a metadata call pending, refreshed the gallery and read all rows without adding a second stuck request. Another test exercised missing or non-finite dimensions.
- The controller tests caught stale text when changing subtitle language on paused iOS video. The updated selection and seek checks verify the new cue, a gap, the next cue and switching subtitles off.

## Earlier build checks and boundaries

Static analysis passed along with 99 Flutter unit and widget tests and 11 Python checks for device targeting, measurements and report integrity. The product also built in an isolated workspace without the development gallery. The packaged APK passed signature and ZIP alignment checks. All 14 ARM64 libraries have load segments aligned for 16 KiB pages. The reusable plugin separately passed 67 core Flutter, 10 example, 7 adapter, 12 Kotlin, 14 native iOS and 20 Python tests. Its Android lint, paused-caption and seek checks passed too.

The updated ARM64 debug APK matched the installed bytes on the 16 KiB API 36 emulator. It opened the ten-video test library on a cold start. The earlier APK used for the format tests matched the bytes installed on API 37. It opened the normal app on a cold launch. The simulator bundle opened the same library on iPhone and iPad. Both builds use the product entry point with no test movies. During the API 37 run the emulator repeatedly reported that its ultra-wideband service could not open `/dev/uwb0`. That service accounted for every process listed in the captured crash buffer. No Luma or codec crash was recorded there.

The project uses Flutter 3.44.9 through FVM. The optional compatibility dependency emits a future Kotlin Gradle Plugin migration warning. Android lint reported one Gradle update advisory and zero errors. The local APK is a debug build for Android ARM64. The iOS product was built for the simulator. Store release settings, production binary size, hardware-only codecs, real iCloud downloads and physical-device interaction with calls, Bluetooth or headphones remain unverified.

The [gallery](index.html) contains real screen captures. Test library titles are illustrative. The ten screenshot footage sources were [Pexels](https://www.pexels.com/license/) IDs 9065048, 34693119, 29493224, 15814631, 34754995, 10881519, 15254152, 5788966, 3998665 and 4977395. The app ships without these movies. The benchmark and long-timeline tests use generated patterns.
