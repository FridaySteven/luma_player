import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
    Locale('zh'),
  ];

  /// No description provided for @mediaImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get mediaImageUnavailable;

  /// No description provided for @mediaRetryImage.
  ///
  /// In en, this message translates to:
  /// **'Retry image'**
  String get mediaRetryImage;

  /// No description provided for @mediaEditAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change profile photo'**
  String get mediaEditAvatar;

  /// No description provided for @mediaImagePosition.
  ///
  /// In en, this message translates to:
  /// **'Image {current} of {total}'**
  String mediaImagePosition(int current, int total);

  /// No description provided for @mediaPreviousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous image'**
  String get mediaPreviousImage;

  /// No description provided for @mediaNextImage.
  ///
  /// In en, this message translates to:
  /// **'Next image'**
  String get mediaNextImage;

  /// No description provided for @mediaChooseSource.
  ///
  /// In en, this message translates to:
  /// **'Choose a source'**
  String get mediaChooseSource;

  /// No description provided for @mediaNothingToRecover.
  ///
  /// In en, this message translates to:
  /// **'There is no interrupted selection to recover.'**
  String get mediaNothingToRecover;

  /// No description provided for @mediaPickerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Media selection is not available in this app or on this platform.'**
  String get mediaPickerUnavailable;

  /// No description provided for @mediaPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Access was denied. Allow camera or photo access in your device settings, then try again.'**
  String get mediaPermissionDenied;

  /// No description provided for @mediaPickerBusy.
  ///
  /// In en, this message translates to:
  /// **'Another selection is already open. Finish it before trying again.'**
  String get mediaPickerBusy;

  /// No description provided for @mediaReadFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not read this file or verify its media details. Choose another file.'**
  String get mediaReadFailed;

  /// No description provided for @mediaPreviewImage.
  ///
  /// In en, this message translates to:
  /// **'Preview image'**
  String get mediaPreviewImage;

  /// No description provided for @mediaRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
  String get mediaRemoveFile;

  /// No description provided for @mediaChooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get mediaChooseFiles;

  /// No description provided for @mediaReplaceSelection.
  ///
  /// In en, this message translates to:
  /// **'Replace selection'**
  String get mediaReplaceSelection;

  /// No description provided for @mediaRecoverSelection.
  ///
  /// In en, this message translates to:
  /// **'Recover interrupted selection'**
  String get mediaRecoverSelection;

  /// No description provided for @mediaTooManyFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose no more than {count} files.'**
  String mediaTooManyFiles(int count);

  /// No description provided for @mediaInvalidType.
  ///
  /// In en, this message translates to:
  /// **'This file type is not allowed. Choose one of the supported formats.'**
  String get mediaInvalidType;

  /// No description provided for @mediaFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Each file must be {size} or smaller.'**
  String mediaFileTooLarge(String size);

  /// No description provided for @mediaInvalidDimensions.
  ///
  /// In en, this message translates to:
  /// **'The image dimensions do not meet this field’s requirements.'**
  String get mediaInvalidDimensions;

  /// No description provided for @mediaInvalidAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Choose an image with a width-to-height ratio of {ratio}.'**
  String mediaInvalidAspectRatio(String ratio);

  /// No description provided for @mediaVideoTooLong.
  ///
  /// In en, this message translates to:
  /// **'Choose a video no longer than {seconds} seconds.'**
  String mediaVideoTooLong(int seconds);

  /// No description provided for @mediaTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get mediaTakePhoto;

  /// No description provided for @mediaRecordVideo.
  ///
  /// In en, this message translates to:
  /// **'Record a video'**
  String get mediaRecordVideo;

  /// No description provided for @mediaGalleryImages.
  ///
  /// In en, this message translates to:
  /// **'Choose images from gallery'**
  String get mediaGalleryImages;

  /// No description provided for @mediaGalleryVideos.
  ///
  /// In en, this message translates to:
  /// **'Choose videos from gallery'**
  String get mediaGalleryVideos;

  /// No description provided for @mediaGalleryMixed.
  ///
  /// In en, this message translates to:
  /// **'Choose images and videos'**
  String get mediaGalleryMixed;

  /// No description provided for @mediaBrowseFiles.
  ///
  /// In en, this message translates to:
  /// **'Browse files'**
  String get mediaBrowseFiles;

  /// No description provided for @appSelectionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search options'**
  String get appSelectionSearch;

  /// No description provided for @appSelectionNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching options.'**
  String get appSelectionNoResults;

  /// No description provided for @appSelectionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get appSelectionDone;

  /// No description provided for @appDiscardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get appDiscardChangesTitle;

  /// No description provided for @appDiscardChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'Your unsaved changes will be lost.'**
  String get appDiscardChangesMessage;

  /// No description provided for @appDiscardChangesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get appDiscardChangesConfirm;

  /// No description provided for @appDiscardChangesKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get appDiscardChangesKeepEditing;

  /// No description provided for @appSkeletonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading content'**
  String get appSkeletonLoading;

  /// No description provided for @appCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String appCountBadge(int count);

  /// No description provided for @internetCheckingMessage.
  ///
  /// In en, this message translates to:
  /// **'Checking internet connection...'**
  String get internetCheckingMessage;

  /// No description provided for @internetOfflineMessage.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your Wi-Fi or mobile data.'**
  String get internetOfflineMessage;

  /// No description provided for @internetReconnectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Connection restored.'**
  String get internetReconnectedMessage;

  /// No description provided for @forceUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get forceUpdateTitle;

  /// No description provided for @forceUpdateMessage.
  ///
  /// In en, this message translates to:
  /// **'This app version is no longer supported. Update now to continue.'**
  String get forceUpdateMessage;

  /// No description provided for @forceUpdateAction.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get forceUpdateAction;

  /// No description provided for @forceUpdateOpenStoreFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not open the store link. Please try again.'**
  String get forceUpdateOpenStoreFailed;

  /// No description provided for @appUpdateOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get appUpdateOptionalTitle;

  /// No description provided for @appUpdateOptionalMessage.
  ///
  /// In en, this message translates to:
  /// **'A newer version of this app is available. Update to get the latest improvements.'**
  String get appUpdateOptionalMessage;

  /// No description provided for @appUpdateVersionSummary.
  ///
  /// In en, this message translates to:
  /// **'Installed {localVersion} · Available {storeVersion}'**
  String appUpdateVersionSummary(String localVersion, String storeVersion);

  /// No description provided for @appUpdateDontShowAgain.
  ///
  /// In en, this message translates to:
  /// **'Don’t show this update again'**
  String get appUpdateDontShowAgain;

  /// No description provided for @appUpdateMaybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe later'**
  String get appUpdateMaybeLater;

  /// No description provided for @relativeTimeNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get relativeTimeNow;

  /// No description provided for @relativeTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String relativeTimeMinutes(int count);

  /// No description provided for @relativeTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String relativeTimeHours(int count);

  /// No description provided for @relativeTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String relativeTimeDays(int count);

  /// No description provided for @relativeTimeWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count}w'**
  String relativeTimeWeeks(int count);

  /// No description provided for @relativeTimeMonths.
  ///
  /// In en, this message translates to:
  /// **'{count}mo'**
  String relativeTimeMonths(int count);

  /// No description provided for @relativeTimeYears.
  ///
  /// In en, this message translates to:
  /// **'{count}y'**
  String relativeTimeYears(int count);

  /// No description provided for @errorUnexpectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorUnexpectedMessage;

  /// No description provided for @errorNetworkConnectionMessage.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your Wi-Fi or mobile data and try again.'**
  String get errorNetworkConnectionMessage;

  /// No description provided for @errorRequestCancelledMessage.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled.'**
  String get errorRequestCancelledMessage;

  /// No description provided for @errorUnexpectedNetworkMessage.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect. Please try again.'**
  String get errorUnexpectedNetworkMessage;

  /// No description provided for @errorServerMessage.
  ///
  /// In en, this message translates to:
  /// **'Server temporarily unavailable. Please try again.'**
  String get errorServerMessage;

  /// No description provided for @errorUnauthorizedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get errorUnauthorizedMessage;

  /// No description provided for @errorValidationMessage.
  ///
  /// In en, this message translates to:
  /// **'Please check your information and try again.'**
  String get errorValidationMessage;

  /// No description provided for @appTextFieldShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get appTextFieldShowPassword;

  /// No description provided for @appTextFieldHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get appTextFieldHidePassword;

  /// No description provided for @appExitPromptMessage.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit.'**
  String get appExitPromptMessage;

  /// No description provided for @appPullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get appPullToRefresh;

  /// No description provided for @appReleaseToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Release to refresh'**
  String get appReleaseToRefresh;

  /// No description provided for @videos.
  ///
  /// In en, this message translates to:
  /// **'All videos'**
  String get videos;

  /// No description provided for @searchVideos.
  ///
  /// In en, this message translates to:
  /// **'Search videos'**
  String get searchVideos;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @importFiles.
  ///
  /// In en, this message translates to:
  /// **'Import from Files'**
  String get importFiles;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Add videos'**
  String get importTitle;

  /// No description provided for @importHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose videos to copy into Luma. Originals stay where they are.'**
  String get importHelp;

  /// No description provided for @importing.
  ///
  /// In en, this message translates to:
  /// **'Importing videos…'**
  String get importing;

  /// No description provided for @refreshLibrary.
  ///
  /// In en, this message translates to:
  /// **'Refresh library'**
  String get refreshLibrary;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @orderDate.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get orderDate;

  /// No description provided for @orderName.
  ///
  /// In en, this message translates to:
  /// **'Title A–Z'**
  String get orderName;

  /// No description provided for @orderLength.
  ///
  /// In en, this message translates to:
  /// **'Longest first'**
  String get orderLength;

  /// No description provided for @orderWatched.
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get orderWatched;

  /// No description provided for @listLayout.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listLayout;

  /// No description provided for @gridLayout.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridLayout;

  /// No description provided for @newBadge.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get newBadge;

  /// No description provided for @continueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get continueWatching;

  /// No description provided for @videoOptions.
  ///
  /// In en, this message translates to:
  /// **'Video options'**
  String get videoOptions;

  /// No description provided for @playVideo.
  ///
  /// In en, this message translates to:
  /// **'Play video'**
  String get playVideo;

  /// No description provided for @playStart.
  ///
  /// In en, this message translates to:
  /// **'Play from start'**
  String get playStart;

  /// No description provided for @resetProgress.
  ///
  /// In en, this message translates to:
  /// **'Clear watch progress'**
  String get resetProgress;

  /// No description provided for @videoInfo.
  ///
  /// In en, this message translates to:
  /// **'Video details'**
  String get videoInfo;

  /// No description provided for @removeCopy.
  ///
  /// In en, this message translates to:
  /// **'Remove imported copy'**
  String get removeCopy;

  /// No description provided for @removeMessage.
  ///
  /// In en, this message translates to:
  /// **'Only the copy stored in Luma will be removed. The original stays in Files.'**
  String get removeMessage;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @deleteVideo.
  ///
  /// In en, this message translates to:
  /// **'Delete video'**
  String get deleteVideo;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteVideosTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete video?} other{Delete {count} videos?}}'**
  String deleteVideosTitle(int count);

  /// No description provided for @deleteOriginals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This video will be deleted from your device library and may also be removed from synced devices.} other{These videos will be deleted from your device library and may also be removed from synced devices.}}'**
  String deleteOriginals(int count);

  /// No description provided for @deleteCopies.
  ///
  /// In en, this message translates to:
  /// **'Only the selected copies in Luma will be removed. The originals in Files will stay where they are.'**
  String get deleteCopies;

  /// No description provided for @deleteMixed.
  ///
  /// In en, this message translates to:
  /// **'Originals will be deleted from your device library and may also be removed from synced devices. For imports, only the copies in Luma will be removed.'**
  String get deleteMixed;

  /// No description provided for @selectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectionCount(int count);

  /// No description provided for @deletingVideos.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deletingVideos;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No videos yet'**
  String get emptyTitle;

  /// No description provided for @emptyInfo.
  ///
  /// In en, this message translates to:
  /// **'Videos saved on this device will appear here. You can also import a video from Files.'**
  String get emptyInfo;

  /// No description provided for @allowTitle.
  ///
  /// In en, this message translates to:
  /// **'Your videos, in one place'**
  String get allowTitle;

  /// No description provided for @allowHelp.
  ///
  /// In en, this message translates to:
  /// **'Allow video access to browse your library, or import individual files. Playback stays on your device.'**
  String get allowHelp;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get allow;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @limitedAccess.
  ///
  /// In en, this message translates to:
  /// **'Only selected videos are visible'**
  String get limitedAccess;

  /// No description provided for @manageAccess.
  ///
  /// In en, this message translates to:
  /// **'Manage access'**
  String get manageAccess;

  /// No description provided for @selectMore.
  ///
  /// In en, this message translates to:
  /// **'Select more videos'**
  String get selectMore;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No videos found'**
  String get noResults;

  /// No description provided for @noResultsHelp.
  ///
  /// In en, this message translates to:
  /// **'Try another title or file extension.'**
  String get noResultsHelp;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @libraryError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the library'**
  String get libraryError;

  /// No description provided for @libraryRetry.
  ///
  /// In en, this message translates to:
  /// **'Check your video access and refresh.'**
  String get libraryRetry;

  /// No description provided for @failedImport.
  ///
  /// In en, this message translates to:
  /// **'Some files couldn’t be imported. Check storage and try again.'**
  String get failedImport;

  /// No description provided for @failedHistory.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save or load watch progress.'**
  String get failedHistory;

  /// No description provided for @failedSettings.
  ///
  /// In en, this message translates to:
  /// **'Open device settings to manage video access.'**
  String get failedSettings;

  /// No description provided for @failedRemove.
  ///
  /// In en, this message translates to:
  /// **'Some videos couldn’t be deleted. Check your access and try again.'**
  String get failedRemove;

  /// No description provided for @deletedApproved.
  ///
  /// In en, this message translates to:
  /// **'Only the videos you approved were deleted.'**
  String get deletedApproved;

  /// No description provided for @results.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get results;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @resolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get resolution;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get type;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get location;

  /// No description provided for @onDevice.
  ///
  /// In en, this message translates to:
  /// **'Device library'**
  String get onDevice;

  /// No description provided for @inLuma.
  ///
  /// In en, this message translates to:
  /// **'Imported copy'**
  String get inLuma;

  /// No description provided for @added.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get added;

  /// No description provided for @fileSize.
  ///
  /// In en, this message translates to:
  /// **'File size'**
  String get fileSize;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @lastPosition.
  ///
  /// In en, this message translates to:
  /// **'Last position'**
  String get lastPosition;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get completed;

  /// No description provided for @loadingVideos.
  ///
  /// In en, this message translates to:
  /// **'Loading videos…'**
  String get loadingVideos;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @replay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replay;

  /// No description provided for @stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get stopped;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next video'**
  String get next;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous video'**
  String get previous;

  /// No description provided for @mute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get mute;

  /// No description provided for @unmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get unmute;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @position.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get position;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More controls'**
  String get more;

  /// No description provided for @options.
  ///
  /// In en, this message translates to:
  /// **'Playback controls'**
  String get options;

  /// No description provided for @playbackDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Playback diagnostics'**
  String get playbackDiagnostics;

  /// No description provided for @copyPlaybackReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get copyPlaybackReport;

  /// No description provided for @reportCopied.
  ///
  /// In en, this message translates to:
  /// **'Report copied'**
  String get reportCopied;

  /// No description provided for @refreshPlaybackReport.
  ///
  /// In en, this message translates to:
  /// **'Refresh report'**
  String get refreshPlaybackReport;

  /// No description provided for @reportCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t copy. Select the text below to copy it manually.'**
  String get reportCopyFailed;

  /// No description provided for @reportPrivacy.
  ///
  /// In en, this message translates to:
  /// **'This report stays on your device until you share it. It excludes video names, paths and content.'**
  String get reportPrivacy;

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get speed;

  /// No description provided for @normal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get normal;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @playOnce.
  ///
  /// In en, this message translates to:
  /// **'Play list once'**
  String get playOnce;

  /// No description provided for @repeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get repeatOne;

  /// No description provided for @repeatAll.
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get repeatAll;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get on;

  /// No description provided for @screenLock.
  ///
  /// In en, this message translates to:
  /// **'Lock controls'**
  String get screenLock;

  /// No description provided for @screenUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock controls'**
  String get screenUnlock;

  /// No description provided for @locked.
  ///
  /// In en, this message translates to:
  /// **'Controls locked'**
  String get locked;

  /// No description provided for @unlocked.
  ///
  /// In en, this message translates to:
  /// **'Controls unlocked'**
  String get unlocked;

  /// No description provided for @lockDirection.
  ///
  /// In en, this message translates to:
  /// **'Lock orientation'**
  String get lockDirection;

  /// No description provided for @autoRotate.
  ///
  /// In en, this message translates to:
  /// **'Auto-rotate'**
  String get autoRotate;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unlock orientation'**
  String get unpin;

  /// No description provided for @landscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get landscape;

  /// No description provided for @portrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get portrait;

  /// No description provided for @rotateWide.
  ///
  /// In en, this message translates to:
  /// **'Rotate to landscape'**
  String get rotateWide;

  /// No description provided for @rotateTall.
  ///
  /// In en, this message translates to:
  /// **'Rotate to portrait'**
  String get rotateTall;

  /// No description provided for @resetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get resetZoom;

  /// No description provided for @fit.
  ///
  /// In en, this message translates to:
  /// **'Fit to screen'**
  String get fit;

  /// No description provided for @fill.
  ///
  /// In en, this message translates to:
  /// **'Fill screen'**
  String get fill;

  /// No description provided for @fillVideo.
  ///
  /// In en, this message translates to:
  /// **'Fill video frame'**
  String get fillVideo;

  /// No description provided for @pip.
  ///
  /// In en, this message translates to:
  /// **'Picture in picture'**
  String get pip;

  /// No description provided for @noPip.
  ///
  /// In en, this message translates to:
  /// **'Picture in picture is unavailable here'**
  String get noPip;

  /// No description provided for @background.
  ///
  /// In en, this message translates to:
  /// **'Background audio'**
  String get background;

  /// No description provided for @backgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Keep listening when you leave the app or lock the screen. Pausing or changing videos turns this off.'**
  String get backgroundHint;

  /// No description provided for @backgroundOn.
  ///
  /// In en, this message translates to:
  /// **'Audio will keep playing in the background'**
  String get backgroundOn;

  /// No description provided for @backgroundOff.
  ///
  /// In en, this message translates to:
  /// **'Background audio off'**
  String get backgroundOff;

  /// No description provided for @backgroundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Play a video with sound to enable background audio'**
  String get backgroundUnavailable;

  /// No description provided for @noAudio.
  ///
  /// In en, this message translates to:
  /// **'No audio track available'**
  String get noAudio;

  /// No description provided for @sleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleep;

  /// No description provided for @sleepHelp.
  ///
  /// In en, this message translates to:
  /// **'Pause playback after'**
  String get sleepHelp;

  /// No description provided for @sleepDone.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer ended'**
  String get sleepDone;

  /// No description provided for @sleepStart.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get sleepStart;

  /// No description provided for @sleepCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel timer'**
  String get sleepCancel;

  /// No description provided for @sleepRemaining.
  ///
  /// In en, this message translates to:
  /// **'Pausing in {time}'**
  String sleepRemaining(String time);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{value} min'**
  String minutes(String value);

  /// No description provided for @customMinutes.
  ///
  /// In en, this message translates to:
  /// **'Custom minutes'**
  String get customMinutes;

  /// No description provided for @minutesRange.
  ///
  /// In en, this message translates to:
  /// **'Enter 1 to 720 minutes'**
  String get minutesRange;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @mediaVolume.
  ///
  /// In en, this message translates to:
  /// **'Media volume'**
  String get mediaVolume;

  /// No description provided for @brightnessUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Brightness control unavailable'**
  String get brightnessUnavailable;

  /// No description provided for @volumeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Volume control unavailable on this output'**
  String get volumeUnavailable;

  /// No description provided for @brightnessGuide.
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down on the left for brightness'**
  String get brightnessGuide;

  /// No description provided for @volumeGuide.
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down on the right for media volume'**
  String get volumeGuide;

  /// No description provided for @abGuide.
  ///
  /// In en, this message translates to:
  /// **'Tap A to mark the start, then B to loop. Tap A–B × to clear.'**
  String get abGuide;

  /// No description provided for @abMarkA.
  ///
  /// In en, this message translates to:
  /// **'Mark start A'**
  String get abMarkA;

  /// No description provided for @abMarkB.
  ///
  /// In en, this message translates to:
  /// **'Mark end B'**
  String get abMarkB;

  /// No description provided for @abWaitB.
  ///
  /// In en, this message translates to:
  /// **'Tap B to loop'**
  String get abWaitB;

  /// No description provided for @abWaitA.
  ///
  /// In en, this message translates to:
  /// **'Seek back and tap A'**
  String get abWaitA;

  /// No description provided for @abGap.
  ///
  /// In en, this message translates to:
  /// **'B must be at least 0.5 s after A'**
  String get abGap;

  /// No description provided for @abCleared.
  ///
  /// In en, this message translates to:
  /// **'A–B cleared'**
  String get abCleared;

  /// No description provided for @abRepeat.
  ///
  /// In en, this message translates to:
  /// **'A–B repeat'**
  String get abRepeat;

  /// No description provided for @abStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get abStart;

  /// No description provided for @abEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get abEnd;

  /// No description provided for @abHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose the start and end of the part you want to repeat.'**
  String get abHelp;

  /// No description provided for @abOne.
  ///
  /// In en, this message translates to:
  /// **'Set start here'**
  String get abOne;

  /// No description provided for @abTwo.
  ///
  /// In en, this message translates to:
  /// **'Set end here'**
  String get abTwo;

  /// No description provided for @abPlay.
  ///
  /// In en, this message translates to:
  /// **'Repeat section'**
  String get abPlay;

  /// No description provided for @abRemove.
  ///
  /// In en, this message translates to:
  /// **'Clear section'**
  String get abRemove;

  /// No description provided for @abActive.
  ///
  /// In en, this message translates to:
  /// **'Repeating {range}'**
  String abActive(String range);

  /// No description provided for @abAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust time'**
  String get abAdjust;

  /// No description provided for @abMinimum.
  ///
  /// In en, this message translates to:
  /// **'Select at least half a second'**
  String get abMinimum;

  /// No description provided for @audioSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Audio & subtitles'**
  String get audioSubtitles;

  /// No description provided for @audioTrack.
  ///
  /// In en, this message translates to:
  /// **'Audio track'**
  String get audioTrack;

  /// No description provided for @subtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get subtitles;

  /// No description provided for @automatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get automatic;

  /// No description provided for @noSubtitles.
  ///
  /// In en, this message translates to:
  /// **'No embedded text subtitles'**
  String get noSubtitles;

  /// No description provided for @notSupported.
  ///
  /// In en, this message translates to:
  /// **'Unavailable for this video'**
  String get notSupported;

  /// No description provided for @gestures.
  ///
  /// In en, this message translates to:
  /// **'Gesture guide'**
  String get gestures;

  /// No description provided for @tapGuide.
  ///
  /// In en, this message translates to:
  /// **'Tap to show or hide controls'**
  String get tapGuide;

  /// No description provided for @seekGuide.
  ///
  /// In en, this message translates to:
  /// **'Swipe left or right to seek'**
  String get seekGuide;

  /// No description provided for @doubleGuide.
  ///
  /// In en, this message translates to:
  /// **'Double-tap either side to skip 5 seconds. Keep tapping to skip farther.'**
  String get doubleGuide;

  /// No description provided for @holdGuide.
  ///
  /// In en, this message translates to:
  /// **'Hold for 2×. Slide left or right to change speed. Slide down to lock or unlock.'**
  String get holdGuide;

  /// No description provided for @zoomGuide.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom and drag with two fingers to move'**
  String get zoomGuide;

  /// No description provided for @backFive.
  ///
  /// In en, this message translates to:
  /// **'Back 5 seconds'**
  String get backFive;

  /// No description provided for @forwardFive.
  ///
  /// In en, this message translates to:
  /// **'Forward 5 seconds'**
  String get forwardFive;

  /// No description provided for @videoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can’t play this video'**
  String get videoUnavailable;

  /// No description provided for @problemSource.
  ///
  /// In en, this message translates to:
  /// **'This file may have moved or access changed. You can try again or choose another video.'**
  String get problemSource;

  /// No description provided for @problemCodec.
  ///
  /// In en, this message translates to:
  /// **'This device couldn’t decode the video. The original file is unchanged.'**
  String get problemCodec;

  /// No description provided for @problemStorage.
  ///
  /// In en, this message translates to:
  /// **'There isn’t enough free space to prepare this video. Free some storage and try again.'**
  String get problemStorage;

  /// No description provided for @problemHeat.
  ///
  /// In en, this message translates to:
  /// **'The device is too warm to prepare this video. Try again when it cools down.'**
  String get problemHeat;

  /// No description provided for @problemMemory.
  ///
  /// In en, this message translates to:
  /// **'This video needs more memory than is available right now.'**
  String get problemMemory;

  /// No description provided for @problemDamage.
  ///
  /// In en, this message translates to:
  /// **'This file appears damaged or incomplete.'**
  String get problemDamage;

  /// No description provided for @cloudTitle.
  ///
  /// In en, this message translates to:
  /// **'Video stored in iCloud'**
  String get cloudTitle;

  /// No description provided for @cloudBody.
  ///
  /// In en, this message translates to:
  /// **'Download this video from Photos to play it on this device.'**
  String get cloudBody;

  /// No description provided for @cloudPlay.
  ///
  /// In en, this message translates to:
  /// **'Download and play'**
  String get cloudPlay;

  /// No description provided for @preparing.
  ///
  /// In en, this message translates to:
  /// **'Opening video…'**
  String get preparing;

  /// No description provided for @checkMovie.
  ///
  /// In en, this message translates to:
  /// **'Checking video…'**
  String get checkMovie;

  /// No description provided for @repackMovie.
  ///
  /// In en, this message translates to:
  /// **'Repackaging video…'**
  String get repackMovie;

  /// No description provided for @repairSound.
  ///
  /// In en, this message translates to:
  /// **'Preparing compatible audio…'**
  String get repairSound;

  /// No description provided for @prepareMovieCopy.
  ///
  /// In en, this message translates to:
  /// **'Creating a smaller video…'**
  String get prepareMovieCopy;

  /// No description provided for @unsupportedSound.
  ///
  /// In en, this message translates to:
  /// **'Audio format unavailable'**
  String get unsupportedSound;

  /// No description provided for @softwareVideo.
  ///
  /// In en, this message translates to:
  /// **'Software video fallback'**
  String get softwareVideo;

  /// No description provided for @softwareVideoHint.
  ///
  /// In en, this message translates to:
  /// **'If the original cannot play, allow lower-resolution playback. Some videos may need a temporary copy. This can use more battery.'**
  String get softwareVideoHint;

  /// No description provided for @reducedPlayback.
  ///
  /// In en, this message translates to:
  /// **'Lower resolution'**
  String get reducedPlayback;

  /// No description provided for @compatibleAudio.
  ///
  /// In en, this message translates to:
  /// **'Compatible audio'**
  String get compatibleAudio;

  /// No description provided for @compatibility.
  ///
  /// In en, this message translates to:
  /// **'Compatibility copy'**
  String get compatibility;

  /// No description provided for @remux.
  ///
  /// In en, this message translates to:
  /// **'Repackaged video'**
  String get remux;

  /// No description provided for @smallCopy.
  ///
  /// In en, this message translates to:
  /// **'Lower-resolution copy'**
  String get smallCopy;

  /// No description provided for @speedLocked.
  ///
  /// In en, this message translates to:
  /// **'Playback speed locked'**
  String get speedLocked;

  /// No description provided for @resumeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t resume at {time}'**
  String resumeUnavailable(String time);

  /// No description provided for @resumed.
  ///
  /// In en, this message translates to:
  /// **'Resumed at {time}'**
  String resumed(String time);

  /// No description provided for @stopHint.
  ///
  /// In en, this message translates to:
  /// **'Last position saved'**
  String get stopHint;

  /// No description provided for @playlist.
  ///
  /// In en, this message translates to:
  /// **'Play queue'**
  String get playlist;

  /// No description provided for @nowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get nowPlaying;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// No description provided for @playbackSaveWarning.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save playback settings'**
  String get playbackSaveWarning;

  /// No description provided for @saveWarning.
  ///
  /// In en, this message translates to:
  /// **'Watch progress could not be saved'**
  String get saveWarning;

  /// No description provided for @screenOrientation.
  ///
  /// In en, this message translates to:
  /// **'Orientation'**
  String get screenOrientation;

  /// No description provided for @controls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get controls;

  /// No description provided for @fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get fullscreen;

  /// No description provided for @videoScale.
  ///
  /// In en, this message translates to:
  /// **'Video size'**
  String get videoScale;

  /// No description provided for @changeSpeed.
  ///
  /// In en, this message translates to:
  /// **'Change speed'**
  String get changeSpeed;

  /// No description provided for @decrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get decrease;

  /// No description provided for @increase.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get increase;

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get hours;

  /// No description provided for @minuteUnits.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get minuteUnits;

  /// No description provided for @secondUnits.
  ///
  /// In en, this message translates to:
  /// **'Seconds'**
  String get secondUnits;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @pipPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing in Picture in Picture'**
  String get pipPlaying;

  /// No description provided for @pipReturn.
  ///
  /// In en, this message translates to:
  /// **'Return to player'**
  String get pipReturn;

  /// No description provided for @jumpTo.
  ///
  /// In en, this message translates to:
  /// **'Go to time'**
  String get jumpTo;

  /// No description provided for @jump.
  ///
  /// In en, this message translates to:
  /// **'Seek'**
  String get jump;

  /// No description provided for @timeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a time within this video'**
  String get timeInvalid;

  /// No description provided for @applyTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get applyTime;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
