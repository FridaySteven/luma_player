# Project guide

`lib/main.dart` starts the product. It has two AutoRoute pages, `LibraryRoute` and `PlayerRoute`. Modal sheets stay on the active page. Routing, navigation gestures, graphics, captions and controls stay in Flutter. The app identifier is `dev.nativevideo.luma`.

## Library and playback

| Source | Responsibility |
| --- | --- |
| [Library domain](../lib/features/library/domain/local_video.dart) | Stable media identifiers, display metadata, watch points, sorting and the queue snapshot. |
| [Library data](../lib/features/library/data/) | Platform discovery, private Files imports, thumbnail scheduling and serialized SQLite history. |
| [Library UI](../lib/features/library/presentation/) | Permission-aware Bloc, search, layout switcher, cards, import actions and per-video options. |
| [Android library bridge](../android/app/src/main/kotlin/dev/nativevideo/luma/VideoLibrary.kt) | Read-only MediaStore cursor, content changes and thumbnails. Uses readable paths directly. A descriptor-only source can require a temporary local copy for playback. [Deletion](../android/app/src/main/kotlin/dev/nativevideo/luma/VideoDeletion.kt) checks the selected video IDs and file revisions before requesting consent. |
| [Android Open with](../android/app/src/main/kotlin/dev/nativevideo/luma/IncomingVideos.kt) | Keeps the current read grant in memory, accepts a content URI and exposes a single pending video to the library. A warm request stops the old player before provider metadata returns. |
| [iOS library bridge](../ios/Runner/VideoLibrary.swift) | PhotoKit results and changes, limited-library picker and local AVAssets. The currently edited composition can require a temporary passthrough export. |
| [Playback rules](../lib/features/player/domain/playback_rules.dart) | Repeat boundaries, queue indices, precise clock input and swipe distance. |
| [Playback preferences](../lib/features/player/data/playback_preferences.dart) | App-wide mute, queue mode and optional software video fallback, available to new player routes immediately. Local writes complete in tap order. |
| [Player session](../lib/features/player/presentation/player_session.dart) | One controller per route, cancellation, selection ownership, progress, timers and queue transitions. |
| [Playback diagnostics](../lib/features/player/presentation/playback_diagnostics.dart) | Keeps a bounded report for one video in memory. The report sheet reads the installed version and inspects recording headers on demand. Only an explicit copy action writes to the clipboard. |
| [Player widgets](../lib/features/player/presentation/widgets/) | Transparent controls, stretching and pan limits, seek indicators, track options, interval editor and timer. |
| [Device levels](../lib/features/player/data/device_levels.dart) | Reads the initial device value and applies requested changes through the app’s [Android](../android/app/src/main/kotlin/dev/nativevideo/luma/DeviceLevels.kt) and [iOS](../ios/Runner/DeviceLevels.swift) channels. The [level controller](../lib/features/player/presentation/level_controller.dart) coalesces pointer updates and ignores late replies. |
| [Player page](../lib/features/player/presentation/screens/player_page.dart) | Native texture, gesture composition, controls, PiP handoff, captions and fullscreen lifecycle. |

The library reads the system index in batches of 160. Imported files are inspected separately. Android metadata reads use a separate executor from gallery access. If one times out, the app can still list filenames and suspends extra probes until that call returns. Refresh retries missing details. The thumbnail cache prioritizes visible work, allows two active loads, limits queued requests to 64 and holds up to 160 compressed entries or 8 MiB. A missing library tile uses a neutral film icon. During playback startup the player can display an existing cover for the current file revision. A cache miss leaves the area clear for the video and avoids opening another video decoder for a still. Permission changes invalidate the cache.

The [movie adapter](https://github.com/FridaySteven/flutter_native_video_player/blob/c5e21fef0591244bbca333dd65a4254c9d0d5262/packages/feed_video_compat/README.md#local-movie-playback) probes rejected local files. The player page displays preparation progress and distinguishes repackaging, replacement audio, on-demand lower resolution, a completed smaller copy and unsupported sound. Only a copy that has shown a frame can be passed to the short-lived replay cache. A cancelled conversion never becomes a library entry.

A saved position travels in the initial native activation together with mute, looping and play intent. A standby frame at zero cannot represent an offset into the movie. The player keeps a maximum three-item source window, with the current item and at most one neighbor on either side. It probes neighbors only after a visible frame. Movie mode uses one native player and at most one neighbor for compressed preloading. The plugin owns the active texture. File resolution, delayed gestures, seeks, thumbnail requests and timer callbacks check which video owns the result. Tapping Next on a failed file stays in the same player page.

`luma-watch.db` stores video identifiers, positions, durations, last-view times and completion flags. Shared preferences store the library view, sort order, mute, playback mode and software video fallback choice. Moving Luma’s volume slider to or from zero also updates mute. The device volume gesture stays independent. A–B loops suspend the queue mode until cleared or the video changes. A new repeat choice replaces any active interval. Progress writes are serialized with reads so quickly closing and reopening picks up the last seek. Repeated saves of the same position are coalesced within one visit. Files, database rows and thumbnails are local. Files imports stream to a new folder in the app cache. Luma checks the byte count before moving a completed copy into Movies. A failed or interrupted read cannot publish a partial file. The product uses no login, API or remote media service. It supplies no network downloader to the compatibility adapter.

A one-finger drag locks its axis and original side once motion is clear. Vertical movement on the left changes brightness for the viewing session. The right side adjusts media output independently of Luma’s mute and volume controls. A second finger hands the gesture to zoom and pan. The native handlers restore the screen on exit and on loss of foreground. They never write the Android system brightness setting. Flutter displays the level and any route limitation.

The [quick A and B buttons](../lib/features/player/presentation/widgets/loop_marks.dart) share the precise editor’s repeat section. A tap during playback asks the current native player for its clock without pausing. If it does not answer within 180 ms the session uses the last known position at tap time. Seeking, opening another item, clearing a point, and leaving the player invalidate late replies.

A tap on the visible center icon acts on release. It stays tappable during buffering without a loading ring. Picture taps use a separate hit target behind that button. A second nearby tap seeks five seconds, then each quick tap on that side adds a step. Their shared parent handles dragging, holding and multi-touch so a seek can start over the button. The player session owns the temporary speed and its lock, independently of screen locking. The player exposes the time control, named switches, quick actions and volume adjustments through Flutter semantics.

Playback feedback sits at the top center below the toolbar, or inside the top safe area with controls hidden. The hold-speed strip and its lock stay at the bottom right. The [seek preview](../lib/features/player/presentation/widgets/seek_feedback.dart) clears a stale picture as soon as the target changes and limits decoding to one read at a time. Only the final seek changes playback.

Library selection follows file identity across list and grid views. Luma confirms a frozen selection before passing gallery IDs to MediaStore or Photos. Android 11 and later use system delete requests in groups of up to 2,000. Android 10 and earlier use the [legacy storage model for batch deletion](https://developer.android.com/training/data-storage/use-cases). Luma requests write access on deletion and verifies that the provider removed each selected file. Photos submits a grouped change. Private imports are removed only from the app’s Movies directory after checking their revision. Only successfully removed IDs are cleared from SQLite.

## Base components

The project retains the Flutter Base shared widget set at `lib/core/widgets`, including components that are only demonstrated in the removable gallery. The product uses the shared refresh container, status widgets, form fields, sheets, dialogs, image rendering, buttons, switches, list rows, chips and toasts.

| Gallery area | Shared modules under `lib/core/widgets` |
| --- | --- |
| Buttons, inputs and forms | `app_button`, `app_checkbox`, `app_switch`, `app_text_field`, `app_date_time_field`, `app_selection_field` |
| Media | `app_media_field`, `app_image`, `app_image_viewer`, `app_network_image`, `app_avatar` |
| Display and examples | `app_label_value`, `app_list_row`, `app_status_chip`, `app_skeleton`, `app_lazy_list_status` |
| Feedback | `app_confirmation_dialog`, `app_primary_bottom_sheet`, `app_toast`, `app_toastification` |
| Scrolling | `app_refresh_scroll_view`, `app_refresh_viewport`, `app_pull_refresh_indicator`, `app_refresh_tab_label`, `app_pagination_listener`, `app_nested_tab_view`, `app_nested_tab_reselection`, `app_status_bar_scroll_to_top` |
| Motion and foundations | `app_animated_reveal`, `app_double_back_exit_scope`, `app_tab_swipe_back_region` |

Luma adds `luma_mark`, `luma_controls` and `orientation_host`. The theme uses Geist with a Chinese fallback. Reused components have support for custom loading images, compact chips, flexible status layouts and a Material ancestor in sheets. The device can decline a preferred orientation. A Flutter viewport fallback rotates the content and insets together, with the rotation disabled during PiP.

The shared storage, configuration, logging, locale and networking foundations remain available. The two product routes do not initialize a remote API client, active update checks or an additional video player. The product uses the platform Files picker and native library bridges. Sample media-picker and update hooks are inactive.

## Development gallery

Home, Settings, examples, mock data, gallery routes and their additional translations live under `lib/demo`. The separate entry point is optional.

```sh
sh lib/demo/generate.sh
fvm flutter run -t lib/demo/main_demo.dart --dart-define-from-file=config/app.json -d emulator-5580
```

Run `bash tool/verify_without_demo.sh` to test a temporary product copy that omits `lib/demo`. It regenerates routes, analyzes the product, runs unit and widget checks and builds an Android debug APK. It leaves the working app untouched.

## Maintenance

- Follow [AGENTS.md](../AGENTS.md) and the SDK pin in `.fvmrc`. Use `codegraph init -y .` on a new checkout, `codegraph query PlayerSession` for navigation and `codegraph sync .` after edits.
- Regenerate product labels with `fvm flutter gen-l10n` after changing `lib/l10n`. Run `sh lib/demo/generate.sh` when keeping the gallery. Regenerate routes with `fvm dart run build_runner build`.
- The icon and splash use a shared Flutter drawing. Regenerate with `fvm flutter test tool/render_mark_test.dart`, `fvm dart run flutter_launcher_icons` and `fvm dart run flutter_native_splash:create`. The mark renderer also produces the Android launch drawables and notification mask. Android 12 launch attributes live in `values-v31`. The native splash generator handles iOS only.
- `feed_video_compat` brings its own native FFmpegKit binaries. The pinned Android dependency emits a Kotlin Gradle Plugin migration warning with Flutter 3.44.9. Documented checks use that SDK. Review native binary size and distribution requirements before a release.
