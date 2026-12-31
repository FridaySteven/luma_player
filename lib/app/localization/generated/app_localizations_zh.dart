// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get mediaImageUnavailable => '图片不可用';

  @override
  String get mediaRetryImage => '重新加载图片';

  @override
  String get mediaEditAvatar => '更换头像';

  @override
  String mediaImagePosition(int current, int total) {
    return '第 $current 张，共 $total 张';
  }

  @override
  String get mediaPreviousImage => '上一张图片';

  @override
  String get mediaNextImage => '下一张图片';

  @override
  String get mediaChooseSource => '选择来源';

  @override
  String get mediaNothingToRecover => '没有可恢复的中断选择。';

  @override
  String get mediaPickerUnavailable => '此应用或平台不支持媒体选择。';

  @override
  String get mediaPermissionDenied => '访问被拒绝。请在设备设置中允许使用相机或照片，然后重试。';

  @override
  String get mediaPickerBusy => '另一个选择窗口已打开。请先完成后再试。';

  @override
  String get mediaReadFailed => '无法读取此文件或验证媒体信息。请选择其他文件。';

  @override
  String get mediaPreviewImage => '预览图片';

  @override
  String get mediaRemoveFile => '移除文件';

  @override
  String get mediaChooseFiles => '选择文件';

  @override
  String get mediaReplaceSelection => '替换所选文件';

  @override
  String get mediaRecoverSelection => '恢复中断的选择';

  @override
  String mediaTooManyFiles(int count) {
    return '最多选择 $count 个文件。';
  }

  @override
  String get mediaInvalidType => '不支持此文件类型。请选择支持的格式。';

  @override
  String mediaFileTooLarge(String size) {
    return '每个文件不得超过 $size。';
  }

  @override
  String get mediaInvalidDimensions => '图片尺寸不符合此字段的要求。';

  @override
  String mediaInvalidAspectRatio(String ratio) {
    return '请选择宽高比为 $ratio 的图片。';
  }

  @override
  String mediaVideoTooLong(int seconds) {
    return '请选择时长不超过 $seconds 秒的视频。';
  }

  @override
  String get mediaTakePhoto => '拍照';

  @override
  String get mediaRecordVideo => '录制视频';

  @override
  String get mediaGalleryImages => '从相册选择图片';

  @override
  String get mediaGalleryVideos => '从相册选择视频';

  @override
  String get mediaGalleryMixed => '选择图片和视频';

  @override
  String get mediaBrowseFiles => '浏览文件';

  @override
  String get appSelectionSearch => '搜索选项';

  @override
  String get appSelectionNoResults => '没有匹配的选项。';

  @override
  String get appSelectionDone => '完成';

  @override
  String get appDiscardChangesTitle => '放弃更改？';

  @override
  String get appDiscardChangesMessage => '未保存的更改将丢失。';

  @override
  String get appDiscardChangesConfirm => '放弃更改';

  @override
  String get appDiscardChangesKeepEditing => '继续编辑';

  @override
  String get appSkeletonLoading => '正在加载内容';

  @override
  String appCountBadge(int count) {
    return '$count 项';
  }

  @override
  String get internetCheckingMessage => '正在检查网络连接...';

  @override
  String get internetOfflineMessage => '无网络连接，请检查 Wi-Fi 或移动数据。';

  @override
  String get internetReconnectedMessage => '连接已恢复。';

  @override
  String get forceUpdateTitle => '需要更新';

  @override
  String get forceUpdateMessage => '当前应用版本已不再支持，请立即更新以继续使用。';

  @override
  String get forceUpdateAction => '立即更新';

  @override
  String get forceUpdateOpenStoreFailed => '无法打开应用商店链接。请重试。';

  @override
  String get appUpdateOptionalTitle => '有可用更新';

  @override
  String get appUpdateOptionalMessage => '此应用有新版本可用。立即更新以获取最新改进。';

  @override
  String appUpdateVersionSummary(String localVersion, String storeVersion) {
    return '当前 $localVersion · 最新 $storeVersion';
  }

  @override
  String get appUpdateDontShowAgain => '不再显示此更新';

  @override
  String get appUpdateMaybeLater => '稍后再说';

  @override
  String get relativeTimeNow => '刚刚';

  @override
  String relativeTimeMinutes(int count) {
    return '$count分钟';
  }

  @override
  String relativeTimeHours(int count) {
    return '$count小时';
  }

  @override
  String relativeTimeDays(int count) {
    return '$count天';
  }

  @override
  String relativeTimeWeeks(int count) {
    return '$count周';
  }

  @override
  String relativeTimeMonths(int count) {
    return '$count个月';
  }

  @override
  String relativeTimeYears(int count) {
    return '$count年';
  }

  @override
  String get errorUnexpectedMessage => '出了点问题，请重试。';

  @override
  String get errorNetworkConnectionMessage => '无网络连接。请检查 Wi-Fi 或移动数据后重试。';

  @override
  String get errorRequestCancelledMessage => '请求已取消。';

  @override
  String get errorUnexpectedNetworkMessage => '无法连接，请重试。';

  @override
  String get errorServerMessage => '服务器暂时不可用，请重试。';

  @override
  String get errorUnauthorizedMessage => '会话已过期，请重新登录。';

  @override
  String get errorValidationMessage => '请检查您的信息后重试。';

  @override
  String get appTextFieldShowPassword => '显示密码';

  @override
  String get appTextFieldHidePassword => '隐藏密码';

  @override
  String get appExitPromptMessage => '再次按返回键退出。';

  @override
  String get appPullToRefresh => '下拉刷新';

  @override
  String get appReleaseToRefresh => '松开刷新';

  @override
  String get videos => '全部视频';

  @override
  String get searchVideos => '搜索视频';

  @override
  String get cancel => '取消';

  @override
  String get done => '完成';

  @override
  String get close => '关闭';

  @override
  String get back => '返回';

  @override
  String get retry => '重试';

  @override
  String get importFiles => '从文件导入';

  @override
  String get importTitle => '添加视频';

  @override
  String get importHelp => '将所选视频复制到 Luma，原文件会保留在原处。';

  @override
  String get importing => '正在导入视频…';

  @override
  String get refreshLibrary => '刷新视频库';

  @override
  String get sortBy => '排序方式';

  @override
  String get orderDate => '最新添加';

  @override
  String get orderName => '标题 A–Z';

  @override
  String get orderLength => '时长最长';

  @override
  String get orderWatched => '最近播放';

  @override
  String get listLayout => '列表视图';

  @override
  String get gridLayout => '网格视图';

  @override
  String get newBadge => '新';

  @override
  String get continueWatching => '继续观看';

  @override
  String get videoOptions => '视频选项';

  @override
  String get playVideo => '播放视频';

  @override
  String get playStart => '从头播放';

  @override
  String get resetProgress => '清除播放进度';

  @override
  String get videoInfo => '视频详情';

  @override
  String get removeCopy => '移除导入的副本';

  @override
  String get removeMessage => '只会移除 Luma 中的副本，原文件不受影响。';

  @override
  String get remove => '移除';

  @override
  String get deleteVideo => '删除视频';

  @override
  String get delete => '删除';

  @override
  String deleteVideosTitle(int count) {
    return '删除 $count 个视频？';
  }

  @override
  String deleteOriginals(int count) {
    return '所选的 $count 个视频将从设备图库中删除，也可能从同步的设备上删除。';
  }

  @override
  String get deleteCopies => '仅移除 Luma 中选中的副本，原文件不受影响。';

  @override
  String get deleteMixed => '图库中的原视频将被删除，也可能从同步的设备上删除。对于导入的视频，仅移除 Luma 中的副本。';

  @override
  String selectionCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get deletingVideos => '正在删除…';

  @override
  String get emptyTitle => '暂无视频';

  @override
  String get emptyInfo => '设备上的视频会显示在这里，也可以从文件导入视频。';

  @override
  String get allowTitle => '集中查看你的视频';

  @override
  String get allowHelp => '允许访问视频以浏览视频库，或单独导入文件。仅在此设备上播放。';

  @override
  String get allow => '允许访问';

  @override
  String get openSettings => '打开设置';

  @override
  String get limitedAccess => '仅显示所选视频';

  @override
  String get manageAccess => '管理访问权限';

  @override
  String get selectMore => '选择更多视频';

  @override
  String get noResults => '未找到视频';

  @override
  String get noResultsHelp => '尝试其他标题或文件扩展名。';

  @override
  String get clearSearch => '清除搜索';

  @override
  String get libraryError => '无法读取视频库';

  @override
  String get libraryRetry => '请检查视频权限后刷新。';

  @override
  String get failedImport => '部分视频导入失败，请检查存储空间后重试。';

  @override
  String get failedHistory => '无法保存或加载播放进度。';

  @override
  String get failedSettings => '请在设备设置中管理视频访问权限。';

  @override
  String get failedRemove => '部分视频无法删除，请检查访问权限后重试。';

  @override
  String get deletedApproved => '仅删除了您已确认的视频。';

  @override
  String get results => '搜索结果';

  @override
  String get duration => '时长';

  @override
  String get resolution => '分辨率';

  @override
  String get type => '格式';

  @override
  String get location => '来源';

  @override
  String get onDevice => '设备视频库';

  @override
  String get inLuma => '导入的副本';

  @override
  String get added => '添加日期';

  @override
  String get fileSize => '文件大小';

  @override
  String get unknown => '未知';

  @override
  String get lastPosition => '上次播放位置';

  @override
  String get completed => '已看完';

  @override
  String get loadingVideos => '正在载入视频…';

  @override
  String get clear => '清除';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get stop => '停止';

  @override
  String get replay => '重新播放';

  @override
  String get stopped => '已停止';

  @override
  String get next => '下一个视频';

  @override
  String get previous => '上一个视频';

  @override
  String get mute => '静音';

  @override
  String get unmute => '取消静音';

  @override
  String get volume => '音量';

  @override
  String get position => '播放位置';

  @override
  String get more => '更多控制';

  @override
  String get options => '播放控制';

  @override
  String get playbackDiagnostics => '播放诊断';

  @override
  String get copyPlaybackReport => '复制报告';

  @override
  String get reportCopied => '报告已复制';

  @override
  String get refreshPlaybackReport => '刷新报告';

  @override
  String get reportCopyFailed => '复制失败。请选中下方文字手动复制。';

  @override
  String get reportPrivacy => '报告仅保存在本机，除非您主动分享。报告不含视频名称、文件路径或视频内容。';

  @override
  String get speed => '播放速度';

  @override
  String get normal => '正常';

  @override
  String get repeat => '循环播放';

  @override
  String get playOnce => '顺序播放';

  @override
  String get repeatOne => '单个循环';

  @override
  String get repeatAll => '列表循环';

  @override
  String get off => '关闭';

  @override
  String get on => '开启';

  @override
  String get screenLock => '锁定控制';

  @override
  String get screenUnlock => '解锁控制';

  @override
  String get locked => '已锁定控制';

  @override
  String get unlocked => '控制已解锁';

  @override
  String get lockDirection => '锁定方向';

  @override
  String get autoRotate => '自动旋转';

  @override
  String get unpin => '解锁方向';

  @override
  String get landscape => '横屏';

  @override
  String get portrait => '竖屏';

  @override
  String get rotateWide => '切换到横屏';

  @override
  String get rotateTall => '切换到竖屏';

  @override
  String get resetZoom => '重置缩放';

  @override
  String get fit => '适应屏幕';

  @override
  String get fill => '填满屏幕';

  @override
  String get fillVideo => '铺满画面';

  @override
  String get pip => '画中画';

  @override
  String get noPip => '当前无法使用画中画';

  @override
  String get background => '后台音频';

  @override
  String get backgroundHint => '切换应用或锁屏后继续播放音频。暂停或切换视频后关闭。';

  @override
  String get backgroundOn => '将在后台继续播放音频';

  @override
  String get backgroundOff => '后台音频已关闭';

  @override
  String get backgroundUnavailable => '播放有声音的视频后可启用后台音频';

  @override
  String get noAudio => '没有可用的音轨';

  @override
  String get sleep => '睡眠定时';

  @override
  String get sleepHelp => '以下时间后暂停';

  @override
  String get sleepDone => '定时已结束';

  @override
  String get sleepStart => '开始计时';

  @override
  String get sleepCancel => '取消定时';

  @override
  String sleepRemaining(String time) {
    return '$time 后暂停';
  }

  @override
  String minutes(String value) {
    return '$value 分钟';
  }

  @override
  String get customMinutes => '自定义分钟';

  @override
  String get minutesRange => '输入 1 到 720 分钟';

  @override
  String get brightness => '亮度';

  @override
  String get mediaVolume => '媒体音量';

  @override
  String get brightnessUnavailable => '无法调节亮度';

  @override
  String get volumeUnavailable => '当前音频输出不支持调节音量';

  @override
  String get brightnessGuide => '在左侧上下滑动调节亮度';

  @override
  String get volumeGuide => '在右侧上下滑动调节媒体音量';

  @override
  String get abGuide => '轻点 A 标记起点，再点 B 开始循环。点 A–B × 取消。';

  @override
  String get abMarkA => '标记起点 A';

  @override
  String get abMarkB => '标记终点 B';

  @override
  String get abWaitB => '点 B 开始循环';

  @override
  String get abWaitA => '向前拖动后点 A';

  @override
  String get abGap => 'B 需在 A 之后至少 0.5 秒';

  @override
  String get abCleared => '已取消 A–B';

  @override
  String get abRepeat => 'A–B 循环';

  @override
  String get abStart => '开始';

  @override
  String get abEnd => '结束';

  @override
  String get abHelp => '选择要循环播放的起点和终点。';

  @override
  String get abOne => '设为起点';

  @override
  String get abTwo => '设为终点';

  @override
  String get abPlay => '循环片段';

  @override
  String get abRemove => '清除片段';

  @override
  String abActive(String range) {
    return '循环播放 $range';
  }

  @override
  String get abAdjust => '调整时间';

  @override
  String get abMinimum => '请选择至少半秒';

  @override
  String get audioSubtitles => '音频和字幕';

  @override
  String get audioTrack => '音轨';

  @override
  String get subtitles => '字幕';

  @override
  String get automatic => '自动';

  @override
  String get noSubtitles => '没有内嵌文字字幕';

  @override
  String get notSupported => '该视频无法使用此功能';

  @override
  String get gestures => '手势说明';

  @override
  String get tapGuide => '轻触显示或隐藏控制';

  @override
  String get seekGuide => '左右滑动调整进度';

  @override
  String get doubleGuide => '双击左侧或右侧快退或快进 5 秒，继续点击可连续跳转。';

  @override
  String get holdGuide => '长按以 2 倍速播放，左右滑动调速，下滑锁定或解锁倍速。';

  @override
  String get zoomGuide => '双指捏合缩放，双指拖动画面';

  @override
  String get backFive => '快退 5 秒';

  @override
  String get forwardFive => '快进 5 秒';

  @override
  String get videoUnavailable => '无法播放视频';

  @override
  String get problemSource => '文件可能已移动或权限已更改。请重试或选择其他视频。';

  @override
  String get problemCodec => '设备无法解码此视频，原始文件未更改。';

  @override
  String get problemStorage => '空间不足，无法准备此视频。请先腾出存储空间，然后重试。';

  @override
  String get problemHeat => '设备温度过高，无法准备此视频。请等待设备降温后重试。';

  @override
  String get problemMemory => '当前可用内存不足。';

  @override
  String get problemDamage => '文件可能已损坏或不完整。';

  @override
  String get cloudTitle => '视频存储在 iCloud 中';

  @override
  String get cloudBody => '从照片下载视频后即可在本设备上播放。';

  @override
  String get cloudPlay => '下载并播放';

  @override
  String get preparing => '正在打开视频…';

  @override
  String get checkMovie => '正在检查视频…';

  @override
  String get repackMovie => '正在重新封装视频…';

  @override
  String get repairSound => '正在转换音频…';

  @override
  String get prepareMovieCopy => '正在创建低分辨率副本…';

  @override
  String get unsupportedSound => '不支持此音频格式';

  @override
  String get softwareVideo => '软件解码备用方案';

  @override
  String get softwareVideoHint =>
      '原视频无法播放时，允许以较低分辨率播放。部分视频可能需要创建临时副本，并可能消耗更多电量。';

  @override
  String get reducedPlayback => '低分辨率';

  @override
  String get compatibleAudio => '兼容音频';

  @override
  String get compatibility => '兼容副本';

  @override
  String get remux => '已重新封装';

  @override
  String get smallCopy => '低分辨率副本';

  @override
  String get speedLocked => '倍速已锁定';

  @override
  String resumeUnavailable(String time) {
    return '无法从 $time 继续播放';
  }

  @override
  String resumed(String time) {
    return '从 $time 继续播放';
  }

  @override
  String get stopHint => '已保存上次播放位置';

  @override
  String get playlist => '播放队列';

  @override
  String get nowPlaying => '正在播放';

  @override
  String get selected => '已选择';

  @override
  String get playbackSaveWarning => '无法保存播放设置';

  @override
  String get saveWarning => '无法保存进度';

  @override
  String get screenOrientation => '方向';

  @override
  String get controls => '控制';

  @override
  String get fullscreen => '全屏';

  @override
  String get videoScale => '视频尺寸';

  @override
  String get changeSpeed => '调整速度';

  @override
  String get decrease => '减少';

  @override
  String get increase => '增加';

  @override
  String get hours => '小时';

  @override
  String get minuteUnits => '分钟';

  @override
  String get secondUnits => '秒';

  @override
  String get remaining => '剩余';

  @override
  String get pipPlaying => '正在使用画中画播放';

  @override
  String get pipReturn => '返回播放器';

  @override
  String get jumpTo => '跳转至';

  @override
  String get jump => '跳转';

  @override
  String get timeInvalid => '请输入视频时长范围内的时间';

  @override
  String get applyTime => '设置时间';
}
