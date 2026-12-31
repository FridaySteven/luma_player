// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mediaImageUnavailable => 'Image unavailable';

  @override
  String get mediaRetryImage => 'Retry image';

  @override
  String get mediaEditAvatar => 'Change profile photo';

  @override
  String mediaImagePosition(int current, int total) {
    return 'Image $current of $total';
  }

  @override
  String get mediaPreviousImage => 'Previous image';

  @override
  String get mediaNextImage => 'Next image';

  @override
  String get mediaChooseSource => 'Choose a source';

  @override
  String get mediaNothingToRecover =>
      'There is no interrupted selection to recover.';

  @override
  String get mediaPickerUnavailable =>
      'Media selection is not available in this app or on this platform.';

  @override
  String get mediaPermissionDenied =>
      'Access was denied. Allow camera or photo access in your device settings, then try again.';

  @override
  String get mediaPickerBusy =>
      'Another selection is already open. Finish it before trying again.';

  @override
  String get mediaReadFailed =>
      'We could not read this file or verify its media details. Choose another file.';

  @override
  String get mediaPreviewImage => 'Preview image';

  @override
  String get mediaRemoveFile => 'Remove file';

  @override
  String get mediaChooseFiles => 'Choose files';

  @override
  String get mediaReplaceSelection => 'Replace selection';

  @override
  String get mediaRecoverSelection => 'Recover interrupted selection';

  @override
  String mediaTooManyFiles(int count) {
    return 'Choose no more than $count files.';
  }

  @override
  String get mediaInvalidType =>
      'This file type is not allowed. Choose one of the supported formats.';

  @override
  String mediaFileTooLarge(String size) {
    return 'Each file must be $size or smaller.';
  }

  @override
  String get mediaInvalidDimensions =>
      'The image dimensions do not meet this field’s requirements.';

  @override
  String mediaInvalidAspectRatio(String ratio) {
    return 'Choose an image with a width-to-height ratio of $ratio.';
  }

  @override
  String mediaVideoTooLong(int seconds) {
    return 'Choose a video no longer than $seconds seconds.';
  }

  @override
  String get mediaTakePhoto => 'Take a photo';

  @override
  String get mediaRecordVideo => 'Record a video';

  @override
  String get mediaGalleryImages => 'Choose images from gallery';

  @override
  String get mediaGalleryVideos => 'Choose videos from gallery';

  @override
  String get mediaGalleryMixed => 'Choose images and videos';

  @override
  String get mediaBrowseFiles => 'Browse files';

  @override
  String get appSelectionSearch => 'Search options';

  @override
  String get appSelectionNoResults => 'No matching options.';

  @override
  String get appSelectionDone => 'Done';

  @override
  String get appDiscardChangesTitle => 'Discard changes?';

  @override
  String get appDiscardChangesMessage => 'Your unsaved changes will be lost.';

  @override
  String get appDiscardChangesConfirm => 'Discard changes';

  @override
  String get appDiscardChangesKeepEditing => 'Keep editing';

  @override
  String get appSkeletonLoading => 'Loading content';

  @override
  String appCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get internetCheckingMessage => 'Checking internet connection...';

  @override
  String get internetOfflineMessage =>
      'No internet connection. Check your Wi-Fi or mobile data.';

  @override
  String get internetReconnectedMessage => 'Connection restored.';

  @override
  String get forceUpdateTitle => 'Update required';

  @override
  String get forceUpdateMessage =>
      'This app version is no longer supported. Update now to continue.';

  @override
  String get forceUpdateAction => 'Update now';

  @override
  String get forceUpdateOpenStoreFailed =>
      'We could not open the store link. Please try again.';

  @override
  String get appUpdateOptionalTitle => 'Update available';

  @override
  String get appUpdateOptionalMessage =>
      'A newer version of this app is available. Update to get the latest improvements.';

  @override
  String appUpdateVersionSummary(String localVersion, String storeVersion) {
    return 'Installed $localVersion · Available $storeVersion';
  }

  @override
  String get appUpdateDontShowAgain => 'Don’t show this update again';

  @override
  String get appUpdateMaybeLater => 'Maybe later';

  @override
  String get relativeTimeNow => 'now';

  @override
  String relativeTimeMinutes(int count) {
    return '${count}m';
  }

  @override
  String relativeTimeHours(int count) {
    return '${count}h';
  }

  @override
  String relativeTimeDays(int count) {
    return '${count}d';
  }

  @override
  String relativeTimeWeeks(int count) {
    return '${count}w';
  }

  @override
  String relativeTimeMonths(int count) {
    return '${count}mo';
  }

  @override
  String relativeTimeYears(int count) {
    return '${count}y';
  }

  @override
  String get errorUnexpectedMessage =>
      'Something went wrong. Please try again.';

  @override
  String get errorNetworkConnectionMessage =>
      'No internet connection. Check your Wi-Fi or mobile data and try again.';

  @override
  String get errorRequestCancelledMessage => 'Request cancelled.';

  @override
  String get errorUnexpectedNetworkMessage =>
      'Unable to connect. Please try again.';

  @override
  String get errorServerMessage =>
      'Server temporarily unavailable. Please try again.';

  @override
  String get errorUnauthorizedMessage =>
      'Your session has expired. Please sign in again.';

  @override
  String get errorValidationMessage =>
      'Please check your information and try again.';

  @override
  String get appTextFieldShowPassword => 'Show password';

  @override
  String get appTextFieldHidePassword => 'Hide password';

  @override
  String get appExitPromptMessage => 'Press back again to exit.';

  @override
  String get appPullToRefresh => 'Pull to refresh';

  @override
  String get appReleaseToRefresh => 'Release to refresh';

  @override
  String get videos => 'All videos';

  @override
  String get searchVideos => 'Search videos';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get close => 'Close';

  @override
  String get back => 'Back';

  @override
  String get retry => 'Try again';

  @override
  String get importFiles => 'Import from Files';

  @override
  String get importTitle => 'Add videos';

  @override
  String get importHelp =>
      'Choose videos to copy into Luma. Originals stay where they are.';

  @override
  String get importing => 'Importing videos…';

  @override
  String get refreshLibrary => 'Refresh library';

  @override
  String get sortBy => 'Sort by';

  @override
  String get orderDate => 'Newest first';

  @override
  String get orderName => 'Title A–Z';

  @override
  String get orderLength => 'Longest first';

  @override
  String get orderWatched => 'Last played';

  @override
  String get listLayout => 'List view';

  @override
  String get gridLayout => 'Grid view';

  @override
  String get newBadge => 'NEW';

  @override
  String get continueWatching => 'Continue watching';

  @override
  String get videoOptions => 'Video options';

  @override
  String get playVideo => 'Play video';

  @override
  String get playStart => 'Play from start';

  @override
  String get resetProgress => 'Clear watch progress';

  @override
  String get videoInfo => 'Video details';

  @override
  String get removeCopy => 'Remove imported copy';

  @override
  String get removeMessage =>
      'Only the copy stored in Luma will be removed. The original stays in Files.';

  @override
  String get remove => 'Remove';

  @override
  String get deleteVideo => 'Delete video';

  @override
  String get delete => 'Delete';

  @override
  String deleteVideosTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count videos?',
      one: 'Delete video?',
    );
    return '$_temp0';
  }

  @override
  String deleteOriginals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'These videos will be deleted from your device library and may also be removed from synced devices.',
      one:
          'This video will be deleted from your device library and may also be removed from synced devices.',
    );
    return '$_temp0';
  }

  @override
  String get deleteCopies =>
      'Only the selected copies in Luma will be removed. The originals in Files will stay where they are.';

  @override
  String get deleteMixed =>
      'Originals will be deleted from your device library and may also be removed from synced devices. For imports, only the copies in Luma will be removed.';

  @override
  String selectionCount(int count) {
    return '$count selected';
  }

  @override
  String get deletingVideos => 'Deleting…';

  @override
  String get emptyTitle => 'No videos yet';

  @override
  String get emptyInfo =>
      'Videos saved on this device will appear here. You can also import a video from Files.';

  @override
  String get allowTitle => 'Your videos, in one place';

  @override
  String get allowHelp =>
      'Allow video access to browse your library, or import individual files. Playback stays on your device.';

  @override
  String get allow => 'Allow access';

  @override
  String get openSettings => 'Open settings';

  @override
  String get limitedAccess => 'Only selected videos are visible';

  @override
  String get manageAccess => 'Manage access';

  @override
  String get selectMore => 'Select more videos';

  @override
  String get noResults => 'No videos found';

  @override
  String get noResultsHelp => 'Try another title or file extension.';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get libraryError => 'Couldn’t read the library';

  @override
  String get libraryRetry => 'Check your video access and refresh.';

  @override
  String get failedImport =>
      'Some files couldn’t be imported. Check storage and try again.';

  @override
  String get failedHistory => 'Couldn’t save or load watch progress.';

  @override
  String get failedSettings => 'Open device settings to manage video access.';

  @override
  String get failedRemove =>
      'Some videos couldn’t be deleted. Check your access and try again.';

  @override
  String get deletedApproved => 'Only the videos you approved were deleted.';

  @override
  String get results => 'Results';

  @override
  String get duration => 'Duration';

  @override
  String get resolution => 'Resolution';

  @override
  String get type => 'Format';

  @override
  String get location => 'Source';

  @override
  String get onDevice => 'Device library';

  @override
  String get inLuma => 'Imported copy';

  @override
  String get added => 'Added';

  @override
  String get fileSize => 'File size';

  @override
  String get unknown => 'Unknown';

  @override
  String get lastPosition => 'Last position';

  @override
  String get completed => 'Watched';

  @override
  String get loadingVideos => 'Loading videos…';

  @override
  String get clear => 'Clear';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get stop => 'Stop';

  @override
  String get replay => 'Replay';

  @override
  String get stopped => 'Stopped';

  @override
  String get next => 'Next video';

  @override
  String get previous => 'Previous video';

  @override
  String get mute => 'Mute';

  @override
  String get unmute => 'Unmute';

  @override
  String get volume => 'Volume';

  @override
  String get position => 'Playback position';

  @override
  String get more => 'More controls';

  @override
  String get options => 'Playback controls';

  @override
  String get playbackDiagnostics => 'Playback diagnostics';

  @override
  String get copyPlaybackReport => 'Copy report';

  @override
  String get reportCopied => 'Report copied';

  @override
  String get refreshPlaybackReport => 'Refresh report';

  @override
  String get reportCopyFailed =>
      'Couldn’t copy. Select the text below to copy it manually.';

  @override
  String get reportPrivacy =>
      'This report stays on your device until you share it. It excludes video names, paths and content.';

  @override
  String get speed => 'Playback speed';

  @override
  String get normal => 'Normal';

  @override
  String get repeat => 'Repeat';

  @override
  String get playOnce => 'Play list once';

  @override
  String get repeatOne => 'Repeat one';

  @override
  String get repeatAll => 'Repeat all';

  @override
  String get off => 'Off';

  @override
  String get on => 'On';

  @override
  String get screenLock => 'Lock controls';

  @override
  String get screenUnlock => 'Unlock controls';

  @override
  String get locked => 'Controls locked';

  @override
  String get unlocked => 'Controls unlocked';

  @override
  String get lockDirection => 'Lock orientation';

  @override
  String get autoRotate => 'Auto-rotate';

  @override
  String get unpin => 'Unlock orientation';

  @override
  String get landscape => 'Landscape';

  @override
  String get portrait => 'Portrait';

  @override
  String get rotateWide => 'Rotate to landscape';

  @override
  String get rotateTall => 'Rotate to portrait';

  @override
  String get resetZoom => 'Reset zoom';

  @override
  String get fit => 'Fit to screen';

  @override
  String get fill => 'Fill screen';

  @override
  String get fillVideo => 'Fill video frame';

  @override
  String get pip => 'Picture in picture';

  @override
  String get noPip => 'Picture in picture is unavailable here';

  @override
  String get background => 'Background audio';

  @override
  String get backgroundHint =>
      'Keep listening when you leave the app or lock the screen. Pausing or changing videos turns this off.';

  @override
  String get backgroundOn => 'Audio will keep playing in the background';

  @override
  String get backgroundOff => 'Background audio off';

  @override
  String get backgroundUnavailable =>
      'Play a video with sound to enable background audio';

  @override
  String get noAudio => 'No audio track available';

  @override
  String get sleep => 'Sleep timer';

  @override
  String get sleepHelp => 'Pause playback after';

  @override
  String get sleepDone => 'Sleep timer ended';

  @override
  String get sleepStart => 'Start timer';

  @override
  String get sleepCancel => 'Cancel timer';

  @override
  String sleepRemaining(String time) {
    return 'Pausing in $time';
  }

  @override
  String minutes(String value) {
    return '$value min';
  }

  @override
  String get customMinutes => 'Custom minutes';

  @override
  String get minutesRange => 'Enter 1 to 720 minutes';

  @override
  String get brightness => 'Brightness';

  @override
  String get mediaVolume => 'Media volume';

  @override
  String get brightnessUnavailable => 'Brightness control unavailable';

  @override
  String get volumeUnavailable => 'Volume control unavailable on this output';

  @override
  String get brightnessGuide => 'Swipe up or down on the left for brightness';

  @override
  String get volumeGuide => 'Swipe up or down on the right for media volume';

  @override
  String get abGuide =>
      'Tap A to mark the start, then B to loop. Tap A–B × to clear.';

  @override
  String get abMarkA => 'Mark start A';

  @override
  String get abMarkB => 'Mark end B';

  @override
  String get abWaitB => 'Tap B to loop';

  @override
  String get abWaitA => 'Seek back and tap A';

  @override
  String get abGap => 'B must be at least 0.5 s after A';

  @override
  String get abCleared => 'A–B cleared';

  @override
  String get abRepeat => 'A–B repeat';

  @override
  String get abStart => 'Start';

  @override
  String get abEnd => 'End';

  @override
  String get abHelp =>
      'Choose the start and end of the part you want to repeat.';

  @override
  String get abOne => 'Set start here';

  @override
  String get abTwo => 'Set end here';

  @override
  String get abPlay => 'Repeat section';

  @override
  String get abRemove => 'Clear section';

  @override
  String abActive(String range) {
    return 'Repeating $range';
  }

  @override
  String get abAdjust => 'Adjust time';

  @override
  String get abMinimum => 'Select at least half a second';

  @override
  String get audioSubtitles => 'Audio & subtitles';

  @override
  String get audioTrack => 'Audio track';

  @override
  String get subtitles => 'Subtitles';

  @override
  String get automatic => 'Automatic';

  @override
  String get noSubtitles => 'No embedded text subtitles';

  @override
  String get notSupported => 'Unavailable for this video';

  @override
  String get gestures => 'Gesture guide';

  @override
  String get tapGuide => 'Tap to show or hide controls';

  @override
  String get seekGuide => 'Swipe left or right to seek';

  @override
  String get doubleGuide =>
      'Double-tap either side to skip 5 seconds. Keep tapping to skip farther.';

  @override
  String get holdGuide =>
      'Hold for 2×. Slide left or right to change speed. Slide down to lock or unlock.';

  @override
  String get zoomGuide => 'Pinch to zoom and drag with two fingers to move';

  @override
  String get backFive => 'Back 5 seconds';

  @override
  String get forwardFive => 'Forward 5 seconds';

  @override
  String get videoUnavailable => 'Can’t play this video';

  @override
  String get problemSource =>
      'This file may have moved or access changed. You can try again or choose another video.';

  @override
  String get problemCodec =>
      'This device couldn’t decode the video. The original file is unchanged.';

  @override
  String get problemStorage =>
      'There isn’t enough free space to prepare this video. Free some storage and try again.';

  @override
  String get problemHeat =>
      'The device is too warm to prepare this video. Try again when it cools down.';

  @override
  String get problemMemory =>
      'This video needs more memory than is available right now.';

  @override
  String get problemDamage => 'This file appears damaged or incomplete.';

  @override
  String get cloudTitle => 'Video stored in iCloud';

  @override
  String get cloudBody =>
      'Download this video from Photos to play it on this device.';

  @override
  String get cloudPlay => 'Download and play';

  @override
  String get preparing => 'Opening video…';

  @override
  String get checkMovie => 'Checking video…';

  @override
  String get repackMovie => 'Repackaging video…';

  @override
  String get repairSound => 'Preparing compatible audio…';

  @override
  String get prepareMovieCopy => 'Creating a smaller video…';

  @override
  String get unsupportedSound => 'Audio format unavailable';

  @override
  String get softwareVideo => 'Software video fallback';

  @override
  String get softwareVideoHint =>
      'If the original cannot play, allow lower-resolution playback. Some videos may need a temporary copy. This can use more battery.';

  @override
  String get reducedPlayback => 'Lower resolution';

  @override
  String get compatibleAudio => 'Compatible audio';

  @override
  String get compatibility => 'Compatibility copy';

  @override
  String get remux => 'Repackaged video';

  @override
  String get smallCopy => 'Lower-resolution copy';

  @override
  String get speedLocked => 'Playback speed locked';

  @override
  String resumeUnavailable(String time) {
    return 'Couldn’t resume at $time';
  }

  @override
  String resumed(String time) {
    return 'Resumed at $time';
  }

  @override
  String get stopHint => 'Last position saved';

  @override
  String get playlist => 'Play queue';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get selected => 'Selected';

  @override
  String get playbackSaveWarning => 'Couldn’t save playback settings';

  @override
  String get saveWarning => 'Watch progress could not be saved';

  @override
  String get screenOrientation => 'Orientation';

  @override
  String get controls => 'Controls';

  @override
  String get fullscreen => 'Full screen';

  @override
  String get videoScale => 'Video size';

  @override
  String get changeSpeed => 'Change speed';

  @override
  String get decrease => 'Decrease';

  @override
  String get increase => 'Increase';

  @override
  String get hours => 'Hours';

  @override
  String get minuteUnits => 'Minutes';

  @override
  String get secondUnits => 'Seconds';

  @override
  String get remaining => 'Remaining';

  @override
  String get pipPlaying => 'Playing in Picture in Picture';

  @override
  String get pipReturn => 'Return to player';

  @override
  String get jumpTo => 'Go to time';

  @override
  String get jump => 'Seek';

  @override
  String get timeInvalid => 'Enter a time within this video';

  @override
  String get applyTime => 'Set time';
}
