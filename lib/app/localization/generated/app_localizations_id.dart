// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get mediaImageUnavailable => 'Gambar tidak tersedia';

  @override
  String get mediaRetryImage => 'Coba muat gambar lagi';

  @override
  String get mediaEditAvatar => 'Ubah foto profil';

  @override
  String mediaImagePosition(int current, int total) {
    return 'Gambar $current dari $total';
  }

  @override
  String get mediaPreviousImage => 'Gambar sebelumnya';

  @override
  String get mediaNextImage => 'Gambar berikutnya';

  @override
  String get mediaChooseSource => 'Pilih sumber';

  @override
  String get mediaNothingToRecover =>
      'Tidak ada pilihan yang terhenti untuk dipulihkan.';

  @override
  String get mediaPickerUnavailable =>
      'Pemilihan media tidak tersedia di aplikasi atau platform ini.';

  @override
  String get mediaPermissionDenied =>
      'Akses ditolak. Izinkan akses kamera atau foto di pengaturan perangkat, lalu coba lagi.';

  @override
  String get mediaPickerBusy =>
      'Pemilihan lain masih terbuka. Selesaikan sebelum mencoba lagi.';

  @override
  String get mediaReadFailed =>
      'File tidak dapat dibaca atau detail medianya tidak dapat diperiksa. Pilih file lain.';

  @override
  String get mediaPreviewImage => 'Pratinjau gambar';

  @override
  String get mediaRemoveFile => 'Hapus file';

  @override
  String get mediaChooseFiles => 'Pilih file';

  @override
  String get mediaReplaceSelection => 'Ganti pilihan';

  @override
  String get mediaRecoverSelection => 'Pulihkan pilihan yang terhenti';

  @override
  String mediaTooManyFiles(int count) {
    return 'Pilih maksimal $count file.';
  }

  @override
  String get mediaInvalidType =>
      'Jenis file ini tidak diizinkan. Pilih format yang didukung.';

  @override
  String mediaFileTooLarge(String size) {
    return 'Ukuran setiap file harus $size atau lebih kecil.';
  }

  @override
  String get mediaInvalidDimensions =>
      'Dimensi gambar tidak memenuhi persyaratan kolom ini.';

  @override
  String mediaInvalidAspectRatio(String ratio) {
    return 'Pilih gambar dengan rasio lebar terhadap tinggi $ratio.';
  }

  @override
  String mediaVideoTooLong(int seconds) {
    return 'Pilih video dengan durasi maksimal $seconds detik.';
  }

  @override
  String get mediaTakePhoto => 'Ambil foto';

  @override
  String get mediaRecordVideo => 'Rekam video';

  @override
  String get mediaGalleryImages => 'Pilih gambar dari galeri';

  @override
  String get mediaGalleryVideos => 'Pilih video dari galeri';

  @override
  String get mediaGalleryMixed => 'Pilih gambar dan video';

  @override
  String get mediaBrowseFiles => 'Jelajahi file';

  @override
  String get appSelectionSearch => 'Cari pilihan';

  @override
  String get appSelectionNoResults => 'Tidak ada pilihan yang cocok.';

  @override
  String get appSelectionDone => 'Selesai';

  @override
  String get appDiscardChangesTitle => 'Buang perubahan?';

  @override
  String get appDiscardChangesMessage =>
      'Perubahan yang belum disimpan akan hilang.';

  @override
  String get appDiscardChangesConfirm => 'Buang perubahan';

  @override
  String get appDiscardChangesKeepEditing => 'Lanjutkan mengedit';

  @override
  String get appSkeletonLoading => 'Memuat konten';

  @override
  String appCountBadge(int count) {
    return '$count item';
  }

  @override
  String get internetCheckingMessage => 'Memeriksa koneksi internet...';

  @override
  String get internetOfflineMessage =>
      'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda.';

  @override
  String get internetReconnectedMessage => 'Koneksi pulih.';

  @override
  String get forceUpdateTitle => 'Pembaruan diperlukan';

  @override
  String get forceUpdateMessage =>
      'Versi aplikasi ini tidak lagi didukung. Perbarui sekarang untuk melanjutkan.';

  @override
  String get forceUpdateAction => 'Perbarui sekarang';

  @override
  String get forceUpdateOpenStoreFailed =>
      'Kami tidak dapat membuka tautan toko aplikasi. Silakan coba lagi.';

  @override
  String get appUpdateOptionalTitle => 'Pembaruan tersedia';

  @override
  String get appUpdateOptionalMessage =>
      'Versi aplikasi ini yang lebih baru tersedia. Perbarui untuk mendapatkan penyempurnaan terbaru.';

  @override
  String appUpdateVersionSummary(String localVersion, String storeVersion) {
    return 'Terpasang $localVersion · Tersedia $storeVersion';
  }

  @override
  String get appUpdateDontShowAgain => 'Jangan tampilkan pembaruan ini lagi';

  @override
  String get appUpdateMaybeLater => 'Nanti saja';

  @override
  String get relativeTimeNow => 'baru saja';

  @override
  String relativeTimeMinutes(int count) {
    return '$count mnt';
  }

  @override
  String relativeTimeHours(int count) {
    return '$count jam';
  }

  @override
  String relativeTimeDays(int count) {
    return '$count hari';
  }

  @override
  String relativeTimeWeeks(int count) {
    return '$count mgg';
  }

  @override
  String relativeTimeMonths(int count) {
    return '$count bln';
  }

  @override
  String relativeTimeYears(int count) {
    return '$count thn';
  }

  @override
  String get errorUnexpectedMessage => 'Terjadi kesalahan. Silakan coba lagi.';

  @override
  String get errorNetworkConnectionMessage =>
      'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda dan coba lagi.';

  @override
  String get errorRequestCancelledMessage => 'Permintaan dibatalkan.';

  @override
  String get errorUnexpectedNetworkMessage =>
      'Tidak dapat terhubung. Silakan coba lagi.';

  @override
  String get errorServerMessage =>
      'Server sementara tidak tersedia. Silakan coba lagi.';

  @override
  String get errorUnauthorizedMessage =>
      'Sesi Anda telah berakhir. Silakan masuk lagi.';

  @override
  String get errorValidationMessage =>
      'Periksa kembali informasi Anda dan coba lagi.';

  @override
  String get appTextFieldShowPassword => 'Tampilkan kata sandi';

  @override
  String get appTextFieldHidePassword => 'Sembunyikan kata sandi';

  @override
  String get appExitPromptMessage => 'Tekan kembali sekali lagi untuk keluar.';

  @override
  String get appPullToRefresh => 'Tarik untuk menyegarkan';

  @override
  String get appReleaseToRefresh => 'Lepaskan untuk menyegarkan';

  @override
  String get videos => 'Semua video';

  @override
  String get searchVideos => 'Cari video';

  @override
  String get cancel => 'Batal';

  @override
  String get done => 'Selesai';

  @override
  String get close => 'Tutup';

  @override
  String get back => 'Kembali';

  @override
  String get retry => 'Coba lagi';

  @override
  String get importFiles => 'Impor dari File';

  @override
  String get importTitle => 'Tambahkan video';

  @override
  String get importHelp =>
      'Pilih video untuk disalin ke Luma. File asli tetap di lokasi semula.';

  @override
  String get importing => 'Mengimpor video…';

  @override
  String get refreshLibrary => 'Muat ulang koleksi';

  @override
  String get sortBy => 'Urutkan menurut';

  @override
  String get orderDate => 'Terbaru';

  @override
  String get orderName => 'Judul A–Z';

  @override
  String get orderLength => 'Terlama';

  @override
  String get orderWatched => 'Terakhir diputar';

  @override
  String get listLayout => 'Tampilan daftar';

  @override
  String get gridLayout => 'Tampilan kisi';

  @override
  String get newBadge => 'BARU';

  @override
  String get continueWatching => 'Lanjutkan menonton';

  @override
  String get videoOptions => 'Opsi video';

  @override
  String get playVideo => 'Putar video';

  @override
  String get playStart => 'Dari awal';

  @override
  String get resetProgress => 'Hapus progres';

  @override
  String get videoInfo => 'Detail video';

  @override
  String get removeCopy => 'Hapus salinan yang diimpor';

  @override
  String get removeMessage =>
      'Hanya salinan di Luma yang akan dihapus. File asli tetap di File.';

  @override
  String get remove => 'Hapus';

  @override
  String get deleteVideo => 'Hapus video';

  @override
  String get delete => 'Hapus';

  @override
  String deleteVideosTitle(int count) {
    return 'Hapus $count video?';
  }

  @override
  String deleteOriginals(int count) {
    return '$count video akan dihapus dari galeri perangkat dan mungkin juga dari perangkat yang disinkronkan.';
  }

  @override
  String get deleteCopies =>
      'Hanya salinan yang dipilih di Luma yang akan dihapus. File asli tetap di File.';

  @override
  String get deleteMixed =>
      'Video asli akan dihapus dari galeri dan mungkin juga dari perangkat yang disinkronkan. Untuk video impor, hanya salinan di Luma yang akan dihapus.';

  @override
  String selectionCount(int count) {
    return '$count dipilih';
  }

  @override
  String get deletingVideos => 'Menghapus…';

  @override
  String get emptyTitle => 'Belum ada video';

  @override
  String get emptyInfo =>
      'Video yang disimpan di perangkat ini akan muncul di sini. Anda juga dapat mengimpor video dari File.';

  @override
  String get allowTitle => 'Semua video Anda di satu tempat';

  @override
  String get allowHelp =>
      'Izinkan akses video untuk melihat koleksi atau impor file satu per satu. Pemutaran dilakukan di perangkat Anda.';

  @override
  String get allow => 'Izinkan akses';

  @override
  String get openSettings => 'Buka pengaturan';

  @override
  String get limitedAccess => 'Hanya video terpilih yang terlihat';

  @override
  String get manageAccess => 'Kelola akses';

  @override
  String get selectMore => 'Pilih video lain';

  @override
  String get noResults => 'Video tidak ditemukan';

  @override
  String get noResultsHelp => 'Coba judul atau ekstensi file lain.';

  @override
  String get clearSearch => 'Hapus pencarian';

  @override
  String get libraryError => 'Koleksi tidak dapat dibaca';

  @override
  String get libraryRetry => 'Periksa akses video dan muat ulang.';

  @override
  String get failedImport =>
      'Gagal mengimpor beberapa file. Periksa penyimpanan dan coba lagi.';

  @override
  String get failedHistory => 'Gagal menyimpan atau memuat progres.';

  @override
  String get failedSettings =>
      'Buka pengaturan perangkat untuk mengelola akses video.';

  @override
  String get failedRemove =>
      'Beberapa video tidak dapat dihapus. Periksa izin akses lalu coba lagi.';

  @override
  String get deletedApproved => 'Hanya video yang Anda setujui yang dihapus.';

  @override
  String get results => 'Hasil';

  @override
  String get duration => 'Durasi';

  @override
  String get resolution => 'Resolusi';

  @override
  String get type => 'Format';

  @override
  String get location => 'Sumber';

  @override
  String get onDevice => 'Koleksi perangkat';

  @override
  String get inLuma => 'Salinan yang diimpor';

  @override
  String get added => 'Ditambahkan';

  @override
  String get fileSize => 'Ukuran file';

  @override
  String get unknown => 'Tidak diketahui';

  @override
  String get lastPosition => 'Posisi terakhir';

  @override
  String get completed => 'Selesai ditonton';

  @override
  String get loadingVideos => 'Memuat video…';

  @override
  String get clear => 'Hapus';

  @override
  String get play => 'Putar';

  @override
  String get pause => 'Jeda';

  @override
  String get stop => 'Berhenti';

  @override
  String get replay => 'Putar ulang';

  @override
  String get stopped => 'Dihentikan';

  @override
  String get next => 'Video berikutnya';

  @override
  String get previous => 'Video sebelumnya';

  @override
  String get mute => 'Bisukan';

  @override
  String get unmute => 'Aktifkan suara';

  @override
  String get volume => 'Volume';

  @override
  String get position => 'Posisi pemutaran';

  @override
  String get more => 'Kontrol lainnya';

  @override
  String get options => 'Kontrol pemutaran';

  @override
  String get playbackDiagnostics => 'Diagnostik pemutaran';

  @override
  String get copyPlaybackReport => 'Salin laporan';

  @override
  String get reportCopied => 'Laporan disalin';

  @override
  String get refreshPlaybackReport => 'Perbarui laporan';

  @override
  String get reportCopyFailed =>
      'Gagal menyalin. Pilih teks di bawah untuk menyalinnya secara manual.';

  @override
  String get reportPrivacy =>
      'Laporan tetap di perangkat hingga Anda membagikannya. Nama, lokasi file, dan isi video tidak disertakan.';

  @override
  String get speed => 'Kecepatan putar';

  @override
  String get normal => 'Normal';

  @override
  String get repeat => 'Ulangi';

  @override
  String get playOnce => 'Putar daftar sekali';

  @override
  String get repeatOne => 'Ulangi satu video';

  @override
  String get repeatAll => 'Ulangi semua';

  @override
  String get off => 'Nonaktif';

  @override
  String get on => 'Aktif';

  @override
  String get screenLock => 'Kunci kontrol';

  @override
  String get screenUnlock => 'Buka kunci kontrol';

  @override
  String get locked => 'Kontrol dikunci';

  @override
  String get unlocked => 'Kontrol aktif';

  @override
  String get lockDirection => 'Kunci orientasi';

  @override
  String get autoRotate => 'Putar otomatis';

  @override
  String get unpin => 'Buka kunci orientasi';

  @override
  String get landscape => 'Lanskap';

  @override
  String get portrait => 'Potret';

  @override
  String get rotateWide => 'Putar ke lanskap';

  @override
  String get rotateTall => 'Putar ke potret';

  @override
  String get resetZoom => 'Atur ulang zoom';

  @override
  String get fit => 'Sesuaikan layar';

  @override
  String get fill => 'Penuhi layar';

  @override
  String get fillVideo => 'Penuhi bingkai video';

  @override
  String get pip => 'Gambar dalam gambar';

  @override
  String get noPip => 'Gambar dalam gambar tidak tersedia';

  @override
  String get background => 'Audio latar belakang';

  @override
  String get backgroundHint =>
      'Terus dengarkan saat keluar atau mengunci layar. Jeda atau ganti video untuk menonaktifkannya.';

  @override
  String get backgroundOn => 'Audio akan terus diputar di latar belakang';

  @override
  String get backgroundOff => 'Audio latar belakang nonaktif';

  @override
  String get backgroundUnavailable =>
      'Putar video dengan suara untuk mengaktifkan audio latar belakang';

  @override
  String get noAudio => 'Tidak ada trek audio';

  @override
  String get sleep => 'Pewaktu tidur';

  @override
  String get sleepHelp => 'Jeda pemutaran setelah';

  @override
  String get sleepDone => 'Waktu tidur habis';

  @override
  String get sleepStart => 'Mulai pewaktu';

  @override
  String get sleepCancel => 'Batalkan pewaktu';

  @override
  String sleepRemaining(String time) {
    return 'Jeda dalam $time';
  }

  @override
  String minutes(String value) {
    return '$value mnt';
  }

  @override
  String get customMinutes => 'Menit khusus';

  @override
  String get minutesRange => 'Masukkan 1 hingga 720 menit';

  @override
  String get brightness => 'Kecerahan';

  @override
  String get mediaVolume => 'Volume media';

  @override
  String get brightnessUnavailable => 'Kecerahan tidak dapat diatur';

  @override
  String get volumeUnavailable => 'Volume tidak dapat diatur pada keluaran ini';

  @override
  String get brightnessGuide =>
      'Geser naik atau turun di kiri untuk mengatur kecerahan';

  @override
  String get volumeGuide =>
      'Geser naik atau turun di kanan untuk mengatur volume media';

  @override
  String get abGuide =>
      'Ketuk A untuk menandai awal, lalu B untuk mengulang. Ketuk A–B × untuk menghapus.';

  @override
  String get abMarkA => 'Tandai awal A';

  @override
  String get abMarkB => 'Tandai akhir B';

  @override
  String get abWaitB => 'Ketuk B untuk mengulang';

  @override
  String get abWaitA => 'Mundur lalu ketuk A';

  @override
  String get abGap => 'B harus setidaknya 0,5 detik setelah A';

  @override
  String get abCleared => 'A–B dihapus';

  @override
  String get abRepeat => 'Ulangi A–B';

  @override
  String get abStart => 'Awal';

  @override
  String get abEnd => 'Akhir';

  @override
  String get abHelp => 'Pilih awal dan akhir bagian yang ingin diulang.';

  @override
  String get abOne => 'Tetapkan awal di sini';

  @override
  String get abTwo => 'Tetapkan akhir di sini';

  @override
  String get abPlay => 'Ulangi bagian';

  @override
  String get abRemove => 'Hapus bagian';

  @override
  String abActive(String range) {
    return 'Mengulangi $range';
  }

  @override
  String get abAdjust => 'Sesuaikan waktu';

  @override
  String get abMinimum => 'Pilih setidaknya setengah detik';

  @override
  String get audioSubtitles => 'Audio & takarir';

  @override
  String get audioTrack => 'Trek audio';

  @override
  String get subtitles => 'Takarir';

  @override
  String get automatic => 'Otomatis';

  @override
  String get noSubtitles => 'Tidak ada takarir teks bawaan';

  @override
  String get notSupported => 'Tidak tersedia untuk video ini';

  @override
  String get gestures => 'Panduan gerakan';

  @override
  String get tapGuide => 'Ketuk untuk menampilkan atau menyembunyikan kontrol';

  @override
  String get seekGuide => 'Geser kiri atau kanan untuk mencari';

  @override
  String get doubleGuide =>
      'Ketuk dua kali di salah satu sisi untuk melompat 5 detik. Terus ketuk untuk melompat lebih jauh.';

  @override
  String get holdGuide =>
      'Tahan untuk 2×. Geser ke kiri atau kanan untuk mengubah kecepatan. Geser ke bawah untuk mengunci atau membuka kunci.';

  @override
  String get zoomGuide => 'Cubit untuk zoom dan geser dua jari untuk berpindah';

  @override
  String get backFive => 'Mundur 5 detik';

  @override
  String get forwardFive => 'Maju 5 detik';

  @override
  String get videoUnavailable => 'Video tidak dapat diputar';

  @override
  String get problemSource =>
      'File mungkin dipindahkan atau akses berubah. Coba lagi atau pilih video lain.';

  @override
  String get problemCodec =>
      'Perangkat tidak dapat mendekode video. File asli tidak berubah.';

  @override
  String get problemStorage =>
      'Ruang kosong tidak cukup untuk menyiapkan video ini. Kosongkan penyimpanan dan coba lagi.';

  @override
  String get problemHeat =>
      'Perangkat terlalu panas untuk menyiapkan video ini. Coba lagi setelah dingin.';

  @override
  String get problemMemory => 'Memori saat ini tidak cukup untuk video ini.';

  @override
  String get problemDamage => 'File ini rusak atau tidak lengkap.';

  @override
  String get cloudTitle => 'Video disimpan di iCloud';

  @override
  String get cloudBody =>
      'Unduh video dari Foto untuk diputar di perangkat ini.';

  @override
  String get cloudPlay => 'Unduh dan putar';

  @override
  String get preparing => 'Membuka video…';

  @override
  String get checkMovie => 'Memeriksa video…';

  @override
  String get repackMovie => 'Mengemas ulang video…';

  @override
  String get repairSound => 'Menyiapkan audio yang kompatibel…';

  @override
  String get prepareMovieCopy => 'Membuat video lebih kecil…';

  @override
  String get unsupportedSound => 'Format audio tidak tersedia';

  @override
  String get softwareVideo => 'Konversi video cadangan';

  @override
  String get softwareVideoHint =>
      'Jika video asli tidak dapat diputar, izinkan pemutaran dengan resolusi lebih rendah. Beberapa video memerlukan salinan sementara. Ini dapat menggunakan lebih banyak daya baterai.';

  @override
  String get reducedPlayback => 'Resolusi rendah';

  @override
  String get compatibleAudio => 'Audio kompatibel';

  @override
  String get compatibility => 'Salinan kompatibel';

  @override
  String get remux => 'Video dikemas ulang';

  @override
  String get smallCopy => 'Salinan resolusi rendah';

  @override
  String get speedLocked => 'Kecepatan dikunci';

  @override
  String resumeUnavailable(String time) {
    return 'Tidak dapat melanjutkan dari $time';
  }

  @override
  String resumed(String time) {
    return 'Dilanjutkan pada $time';
  }

  @override
  String get stopHint => 'Posisi terakhir disimpan';

  @override
  String get playlist => 'Antrean putar';

  @override
  String get nowPlaying => 'Sedang diputar';

  @override
  String get selected => 'Dipilih';

  @override
  String get playbackSaveWarning => 'Pengaturan pemutaran tidak dapat disimpan';

  @override
  String get saveWarning => 'Progres tidak dapat disimpan';

  @override
  String get screenOrientation => 'Orientasi';

  @override
  String get controls => 'Kontrol';

  @override
  String get fullscreen => 'Layar penuh';

  @override
  String get videoScale => 'Ukuran video';

  @override
  String get changeSpeed => 'Ubah kecepatan';

  @override
  String get decrease => 'Kurangi';

  @override
  String get increase => 'Tambah';

  @override
  String get hours => 'Jam';

  @override
  String get minuteUnits => 'Menit';

  @override
  String get secondUnits => 'Detik';

  @override
  String get remaining => 'Tersisa';

  @override
  String get pipPlaying => 'Diputar dalam Gambar dalam Gambar';

  @override
  String get pipReturn => 'Kembali ke pemutar';

  @override
  String get jumpTo => 'Lompat ke waktu';

  @override
  String get jump => 'Lompat';

  @override
  String get timeInvalid => 'Masukkan waktu dalam durasi video';

  @override
  String get applyTime => 'Tetapkan waktu';
}
