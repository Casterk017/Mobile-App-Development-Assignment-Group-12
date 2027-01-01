import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Session-only by default. The host may inject preference persistence.
/// The host owns this controller and must dispose it after its application.
class LocaleController extends ChangeNotifier {
  LocaleController({
    Locale initialLocale = const Locale('en'),
    this.savePreference,
  }) : _locale = supportedLocales.firstWhere(
         (item) => item.languageCode == initialLocale.languageCode,
         orElse: () => supportedLocales.first,
       );

  static const supportedLocales = [Locale('en'), Locale('ms'), Locale('zh')];
  final Future<void> Function(Locale locale)? savePreference;
  Locale _locale;
  bool _saving = false;
  bool _disposed = false;
  Locale get locale => _locale;
  bool get saving => _saving;
  bool get persistsPreference => savePreference != null;

  Future<void> select(Locale value) async {
    if (_saving || value == _locale) return;
    if (!supportedLocales.contains(value)) throw ArgumentError.value(value);
    _saving = true;
    notifyListeners();
    try {
      await savePreference?.call(value);
      if (!_disposed) _locale = value;
    } finally {
      if (!_disposed) {
        _saving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Small standard Localizations delegate, scoped to the five student features.
/// Replace with the team's generated ARB resources when that contract exists.
class CampusStrings {
  const CampusStrings(this.locale, [this.material]);
  final Locale locale;
  final MaterialLocalizations? material;
  static const delegate = _CampusStringsDelegate();
  static CampusStrings of(BuildContext context) => CampusStrings(
    Localizations.localeOf(context),
    MaterialLocalizations.of(context),
  );

  String t(String key) {
    final values = translations[key];
    assert(values != null, 'Missing CampusSafe translation: $key');
    final index = switch (locale.languageCode) {
      'ms' => 1,
      'zh' => 2,
      _ => 0,
    };
    return values?[index] ?? key;
  }

  /// Backend categories may grow independently of the app's translated labels.
  String reportCategory(String key) =>
      translations.containsKey(key) ? t(key) : key.replaceAll('_', ' ');

  String date(DateTime value, {bool time = true, bool showZone = false}) {
    final local = value.toLocal();
    if (material case final formatter?) {
      final date = formatter.formatShortDate(local);
      final offset = local.timeZoneOffset;
      final zone =
          'UTC${offset.isNegative ? '-' : '+'}${offset.inHours.abs().toString().padLeft(2, '0')}:${(offset.inMinutes.abs() % 60).toString().padLeft(2, '0')}';
      return time
          ? '$date · ${formatter.formatTimeOfDay(TimeOfDay.fromDateTime(local))}${showZone ? ' ($zone)' : ''}'
          : date;
    }
    final date =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
    return time
        ? '$date · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}'
        : date;
  }

  static const Map<String, List<String>> translations = {
    "chatCommunitySection": ["Community", "Komuniti", "\u793e\u533a"],
    "chatOpenConversation": [
      "View conversation",
      "Lihat perbualan",
      "\u67e5\u770b\u804a\u5929",
    ],
    "chatStartConversation": [
      "Start a conversation",
      "Mulakan perbualan",
      "\u5f00\u59cb\u804a\u5929",
    ],
    "chatPreviewUnavailable": [
      "Message previews could not be updated.",
      "Pratonton mesej tidak dapat dikemas kini.",
      "\u65e0\u6cd5\u66f4\u65b0\u6d88\u606f\u9884\u89c8\u3002",
    ],
    'authStudentSignInCaption': [
      'Sign in to your student account.',
      'Log masuk ke akaun pelajar anda.',
      '登录您的学生账户。',
    ],
    'authStudentEmail': ['Student email', 'E-mel pelajar', '学生邮箱'],
    'authJoinCaption': [
      'Join CampusSafe.',
      'Sertai CampusSafe.',
      '加入 CampusSafe。',
    ],
    'authFullName': ['Full name', 'Nama penuh', '姓名'],
    'authFullNameHint': ['Your full name', 'Nama penuh anda', '您的姓名'],
    'authCommunityAlias': ['Community alias', 'Nama samaran komuniti', '社区昵称'],
    'authAliasPlaceholder': [
      'Choose a display alias',
      'Pilih nama samaran',
      '选择显示昵称',
    ],
    'notifications': ['Notifications', 'Pemberitahuan', '通知'],
    'noNewNotifications': [
      'No new notifications',
      'Tiada pemberitahuan baharu',
      '暂无新通知',
    ],
    'unreadSyncError': [
      'Unread counts could not be updated',
      'Bilangan belum dibaca gagal dikemas kini',
      '未读数量更新失败',
    ],
    'activityStorageError': [
      'Read status could not be saved on this device.',
      'Status bacaan tidak dapat disimpan pada peranti ini.',
      '无法在此设备上保存已读状态。',
    ],
    'reportNotificationMessage': [
      'Report {id} updated to {status}',
      'Laporan {id} dikemas kini kepada {status}',
      '报告 {id} 已更新为{status}',
    ],
    "homeWelcomeBack": ["Welcome back,", "Selamat kembali,", "?????"],
    "homeMapInstruction": [
      "Tap a red pin to report",
      "Ketik pin merah untuk melapor",
      "点击红色图钉提交报告",
    ],
    "homeEmergencyContacts": [
      "View emergency contacts",
      "Lihat nombor kecemasan",
      "????????",
    ],
    "photoChooseGallery": [
      "Choose from gallery",
      "Pilih daripada galeri",
      "?????",
    ],
    "photoTakeCamera": ["Take photo", "Ambil foto", "??"],
    "photoCameraDenied": [
      "Camera access was denied. Allow it in app settings, or choose a photo from your gallery.",
      "Akses kamera ditolak. Benarkan dalam tetapan aplikasi atau pilih foto daripada galeri.",
      "?????????????????????????????",
    ],
    "photoGalleryDenied": [
      "Photo access was denied. Allow it in app settings, or try taking a photo.",
      "Akses foto ditolak. Benarkan dalam tetapan aplikasi atau cuba ambil foto.",
      "??????????????????????????",
    ],
    "photoCameraUnavailable": [
      "No camera app is available. Choose a photo from your gallery instead.",
      "Tiada aplikasi kamera tersedia. Pilih foto daripada galeri.",
      "???????????????????",
    ],
    "photoPickerBusy": [
      "The camera or photo picker is already open. Finish or cancel it first.",
      "Kamera atau pemilih foto masih terbuka. Selesaikan atau batalkan dahulu.",
      "????????????????????",
    ],
    "photoRecoveryFailed": [
      "Interrupted photos could not be recovered. Please select or take them again.",
      "Foto yang terganggu tidak dapat dipulihkan. Sila pilih atau ambil semula.",
      "???????????????????",
    ],
    "photoRecoveredPrompt": [
      "Photos from an interrupted selection were recovered. Review them before attaching to this report.",
      "Foto daripada pilihan yang terganggu telah dipulihkan. Semak sebelum melampirkan pada laporan ini.",
      "??????????????????????????",
    ],
    "photoAttachRecovered": [
      "Attach these photos",
      "Lampirkan foto ini",
      "??????",
    ],
    'reportNewHeading': ['New report', 'Laporan baharu', '\u65b0\u62a5\u544a'],
    'reportShortTitle': ['Title', 'Tajuk', '\u6807\u9898'],
    'reportEvidenceHeading': ['Evidence', 'Bukti', '\u8bc1\u636e'],
    'reportInformation': [
      'Report information',
      'Maklumat laporan',
      '\u62a5\u544a\u4fe1\u606f',
    ],
    'reportGpsOption': [
      'Use current location (optional)',
      'Guna lokasi semasa (pilihan)',
      '\u4f7f\u7528\u5f53\u524d\u4f4d\u7f6e\uff08\u53ef\u9009\uff09',
    ],
    'rankingShowAll': [
      'Show all rankings',
      'Lihat semua kedudukan',
      '\u663e\u793a\u5168\u90e8\u6392\u540d',
    ],
    'rankingShowLess': ['Show less', 'Lihat sedikit', '\u6536\u8d77'],
    "authSignInCaption": [
      "Sign in to your account.",
      "Log masuk ke akaun anda.",
      "\u767b\u5f55\u60a8\u7684\u8d26\u6237\u3002",
    ],
    "authEmailLabel": [
      "Email address",
      "Alamat e-mel",
      "\u90ae\u7bb1\u5730\u5740",
    ],
    "authNewHere": [
      "New to CampusSafe?",
      "Baru di CampusSafe?",
      "\u9996\u6b21\u4f7f\u7528 CampusSafe\uff1f",
    ],
    "authAlreadyRegistered": [
      "Already registered?",
      "Sudah berdaftar?",
      "\u5df2\u6709\u8d26\u6237\uff1f",
    ],
    "authCreateTitle": [
      "Create your account",
      "Cipta akaun anda",
      "\u521b\u5efa\u60a8\u7684\u8d26\u6237",
    ],
    "authAliasHint": [
      "Shown in community and ranking.",
      "Dipaparkan dalam komuniti dan kedudukan.",
      "\u663e\u793a\u5728\u793e\u533a\u548c\u6392\u884c\u699c\u4e2d\u3002",
    ],
    "authPasswordHint": [
      "At least 8 characters.",
      "Sekurang-kurangnya 8 aksara.",
      "\u81f3\u5c11 8 \u4e2a\u5b57\u7b26\u3002",
    ],

    "mapChooseLocation": [
      "Choose a location",
      "Pilih lokasi",
      "\u9009\u62e9\u5730\u70b9",
    ],
    "mapLocationCount": [
      "{count} locations",
      "{count} lokasi",
      "{count} \u4e2a\u5730\u70b9",
    ],
    "mapLocationDetails": [
      "Location details",
      "Butiran lokasi",
      "\u5730\u70b9\u8be6\u60c5",
    ],

    "designNeedHelp": [
      "Emergency help",
      "Bantuan kecemasan",
      "\u7d27\u6025\u6c42\u52a9",
    ],
    "designCampusCommunity": [
      "Campus community",
      "Komuniti kampus",
      "\u6821\u56ed\u793e\u533a",
    ],
    "designCommunitySubtitle": [
      "Student safety discussion",
      "Perbincangan keselamatan pelajar",
      "\u5b66\u751f\u5b89\u5168\u8ba8\u8bba",
    ],
    "designMessageCommunity": [
      "Message the community",
      "Mesej komuniti",
      "\u53d1\u9001\u793e\u533a\u6d88\u606f",
    ],
    "designAdminRole": ["Admin", "Pentadbir", "\u7ba1\u7406\u5458"],
    "designYourRanking": [
      "Your ranking",
      "Kedudukan anda",
      "\u60a8\u7684\u6392\u540d",
    ],
    "designPointsColumn": ["Points", "Mata", "\u79ef\u5206"],
    "designRankColumn": ["Rank", "Kedudukan", "\u6392\u540d"],
    "designContributorColumn": [
      "Contributor",
      "Penyumbang",
      "\u8d21\u732e\u8005",
    ],
    "mapZoomIn": ["Zoom in", "Zum masuk", "\u653e\u5927"],
    "mapZoomOut": ["Zoom out", "Zum keluar", "\u7f29\u5c0f"],
    "mapSelectRedPin": [
      "Select a red pin",
      "Pilih pin merah",
      "\u9009\u62e9\u7ea2\u8272\u56fe\u9489",
    ],
    "reportReceiptMessage": [
      "Your report has been received.",
      "Laporan anda telah diterima.",
      "\u60a8\u7684\u62a5\u544a\u5df2\u6536\u5230\u3002",
    ],
    "receiptReportId": ["Report ID", "ID laporan", "\u62a5\u544a\u7f16\u53f7"],
    "receiptViewReports": [
      "View my reports",
      "Lihat laporan saya",
      "\u67e5\u770b\u6211\u7684\u62a5\u544a",
    ],
    "mapReportHeading": [
      "Report an incident",
      "Laporkan melalui peta",
      "\u901a\u8fc7\u5730\u56fe\u62a5\u544a\u4e8b\u4ef6",
    ],
    "mapReportInstruction": [
      "Select a red pin on the campus map.",
      "Ketik pin merah bagi kawasan yang ingin anda laporkan.",
      "\u70b9\u51fb\u60a8\u8981\u62a5\u544a\u4e8b\u4ef6\u533a\u57df\u7684\u7ea2\u8272\u56fe\u9489\u3002",
    ],
    "mockContactLabel": [
      "Demo only",
      "Demo sahaja",
      "\u4ec5\u4f9b\u6f14\u793a",
    ],
    "mockContactNotice": [
      "Demo number only. No call is available.",
      "Nombor demo sahaja. Panggilan tidak tersedia.",
      "\u4ec5\u4e3a\u6f14\u793a\u53f7\u7801\uff0c\u65e0\u6cd5\u62e8\u6253\u3002",
    ],
    "designSafetyContacts": [
      "Safety contacts",
      "Hubungi keselamatan",
      "\u5b89\u5168\u8054\u7cfb\u65b9\u5f0f",
    ],
    "designDialerNotice": [
      "No call is placed automatically.",
      "Tiada panggilan dibuat secara automatik.",
      "\u4e0d\u4f1a\u81ea\u52a8\u62e8\u6253\u7535\u8bdd\u3002",
    ],
    "designImmediateDanger": [
      "Immediate danger?",
      "Bahaya segera?",
      "\u7d27\u6025\u5371\u9669\uff1f",
    ],
    "designIncidentDetails": [
      "Incident details",
      "Butiran kejadian",
      "\u4e8b\u4ef6\u8be6\u60c5",
    ],
    "designEvidence": [
      "Evidence \u00b7 optional",
      "Bukti \u00b7 pilihan",
      "\u8bc1\u636e \u00b7 \u53ef\u9009",
    ],
    "designCheckInbox": [
      "Check your inbox",
      "Semak peti masuk anda",
      "\u8bf7\u67e5\u6536\u90ae\u4ef6",
    ],
    "designChoosePassword": [
      "Choose a new password",
      "Pilih kata laluan baharu",
      "\u8bbe\u7f6e\u65b0\u5bc6\u7801",
    ],
    "designPasswordMinimum": [
      "At least 8 characters",
      "Sekurang-kurangnya 8 aksara",
      "\u81f3\u5c118\u4e2a\u5b57\u7b26",
    ],
    "designReviewUpdates": [
      "Track status updates in My Reports.",
      "Ikuti kemas kini status dalam Laporan Saya.",
      "\u5728\u6211\u7684\u62a5\u544a\u4e2d\u67e5\u770b\u5904\u7406\u8fdb\u5ea6\u3002",
    ],
    "designGpsAttached": [
      "GPS attached",
      "GPS dilampirkan",
      "\u5df2\u9644\u52a0GPS",
    ],
    "designGpsNotAttached": [
      "GPS not attached",
      "GPS tidak dilampirkan",
      "\u672a\u9644\u52a0GPS",
    ],

    "reportPhotos": [
      "Photos (optional)",
      "Foto (pilihan)",
      "\u7167\u7247\uff08\u53ef\u9009\uff09",
    ],
    "photoRequirements": [
      "Up to 5 photos \u00b7 JPEG, PNG or WebP \u00b7 10 MB each",
      "Sehingga 5 foto \u00b7 JPEG, PNG atau WebP \u00b7 10 MB setiap foto",
      "\u6700\u591a5\u5f20\u7167\u7247 \u00b7 JPEG\u3001PNG\u6216WebP \u00b7 \u6bcf\u5f2010 MB",
    ],
    "addPhotos": ["Add photos", "Tambah foto", "\u6dfb\u52a0\u7167\u7247"],
    "removePhoto": ["Remove photo", "Buang foto", "\u5220\u9664\u7167\u7247"],
    "photoPicking": [
      "Selecting photos...",
      "Memilih foto...",
      "\u6b63\u5728\u9009\u62e9\u7167\u7247...",
    ],
    "photoInvalid": [
      "Choose a JPEG, PNG or WebP image no larger than 10 MiB.",
      "Pilih imej JPEG, PNG atau WebP tidak melebihi 10 MiB.",
      "\u8bf7\u9009\u62e9\u4e0d\u8d85\u8fc710 MiB\u7684JPEG\u3001PNG\u6216WebP\u7167\u7247\u3002",
    ],
    "photoLimit": [
      "You can attach up to 5 photos.",
      "Anda boleh melampirkan sehingga 5 foto.",
      "\u6700\u591a\u53ef\u6dfb\u52a05\u5f20\u7167\u7247\u3002",
    ],
    "photoPickFailed": [
      "Photos could not be selected. Please try again.",
      "Foto tidak dapat dipilih. Sila cuba lagi.",
      "\u65e0\u6cd5\u9009\u62e9\u7167\u7247\uff0c\u8bf7\u91cd\u8bd5\u3002",
    ],
    "reportGpsCurrent": [
      "Current location",
      "Lokasi semasa",
      "\u5f53\u524d\u4f4d\u7f6e",
    ],
    "reportGpsOptional": [
      "Optional GPS attachment",
      "Lampiran GPS pilihan",
      "\u53ef\u9009GPS\u9644\u4ef6",
    ],
    "reportGpsGet": [
      "Get location",
      "Dapatkan lokasi",
      "\u83b7\u53d6\u4f4d\u7f6e",
    ],
    "reportGpsLoading": [
      "Getting location...",
      "Mendapatkan lokasi...",
      "\u6b63\u5728\u83b7\u53d6\u4f4d\u7f6e...",
    ],
    "reportGpsAttached": [
      "Location attached",
      "Lokasi dilampirkan",
      "\u5df2\u6dfb\u52a0\u4f4d\u7f6e",
    ],
    "reportGpsRemove": ["Remove", "Buang", "\u79fb\u9664"],
    "reportGpsRetry": ["Try again", "Cuba lagi", "\u91cd\u8bd5"],
    "homeLocationDenied": [
      "You haven\u2019t provided your current location, but you can still report an incident.",
      "Anda belum memberikan lokasi semasa anda, tetapi anda masih boleh melaporkan kejadian.",
      "\u60a8\u672a\u63d0\u4f9b\u5f53\u524d\u4f4d\u7f6e\uff0c\u4f46\u4ecd\u53ef\u62a5\u544a\u4e8b\u4ef6\u3002",
    ],
    "homeLocationOutside": [
      "You appear to be outside campus, but you can still report an incident.",
      "Anda kelihatan berada di luar kampus, tetapi anda masih boleh melaporkan kejadian.",
      "\u60a8\u4f3c\u4e4e\u5728\u6821\u56ed\u5916\uff0c\u4f46\u4ecd\u53ef\u62a5\u544a\u4e8b\u4ef6\u3002",
    ],
    "reportFilterAll": [
      "All reports",
      "Semua laporan",
      "\u5168\u90e8\u62a5\u544a",
    ],
    "reportLoadingCategories": [
      "Loading categories",
      "Memuatkan kategori",
      "\u6b63\u5728\u52a0\u8f7d\u7c7b\u522b",
    ],
    "outboxOnDevice": ["On this device", "Pada peranti ini", "????"],
    "outboxSync": ["Sync", "Segerak", "??"],
    "outboxAutoUpload": [
      "Uploads automatically when connected.",
      "Dimuat naik secara automatik apabila disambungkan.",
      "?????????",
    ],
    "outboxWaiting": ["Waiting", "Menunggu", "???"],
    "outboxNeedsCheck": ["Needs checking", "Perlu disemak", "???"],
    "outboxFailed": ["Failed", "Gagal", "??"],
    "outboxSubmitted": ["Submitted", "Dihantar", "???"],
    "outboxViewDetails": ["View details", "Lihat butiran", "????"],
    "outboxReview": ["Review", "Semak", "??"],
    "outboxPhoto": ["{count} photo", "{count} foto", "{count} ???"],
    "outboxPhotos": ["{count} photos", "{count} foto", "{count} ???"],
    "outboxActions": [
      "Saved report actions",
      "Tindakan laporan tersimpan",
      "???????",
    ],
    "outboxOfflineLabel": ["Offline", "Luar talian", "??"],
    "outboxUpdated": ["Updated", "Dikemas kini", "???"],
    "outboxOfflineInfo": [
      "About saved report history",
      "Tentang sejarah laporan tersimpan",
      "??????????",
    ],
    "outboxSubmittedReports": [
      "Submitted reports",
      "Laporan dihantar",
      "??????",
    ],
    "outboxFinishingBody": [
      "Your report has been submitted. The device copy is being updated.",
      "Laporan anda telah dihantar. Salinan peranti sedang dikemas kini.",
      "??????????????????",
    ],
    "offlineOutbox": [
      "Saved to send",
      "Disimpan untuk dihantar",
      "\u5f85\u53d1\u9001\u62a5\u544a",
    ],
    "offlineSyncing": [
      "Sending...",
      "Menghantar...",
      "\u6b63\u5728\u53d1\u9001...",
    ],
    "offlineSyncNow": ["Sync now", "Segerakkan", "\u7acb\u5373\u540c\u6b65"],
    "offlineSyncError": [
      "Could not sync. Your saved reports remain on this device.",
      "Tidak dapat menyegerak. Laporan masih disimpan pada peranti ini.",
      "\u540c\u6b65\u5931\u8d25\uff0c\u62a5\u544a\u4ecd\u4fdd\u5b58\u5728\u6b64\u8bbe\u5907\u3002",
    ],
    "offlineWaiting": [
      "Waiting to send",
      "Menunggu penghantaran",
      "\u7b49\u5f85\u53d1\u9001",
    ],
    "offlineSendFailed": [
      "Could not send",
      "Tidak dapat dihantar",
      "\u65e0\u6cd5\u53d1\u9001",
    ],
    "offlineFinishing": [
      "Submitted; finishing local cleanup",
      "Telah dihantar; menyelesaikan kemas kini tempatan",
      "\u5df2\u63d0\u4ea4\uff0c\u6b63\u5728\u5b8c\u6210\u672c\u5730\u66f4\u65b0",
    ],
    "offlineNeedsCheck": [
      "Submission needs checking",
      "Penghantaran perlu disemak",
      "\u9700\u8981\u6838\u5bf9\u63d0\u4ea4\u72b6\u6001",
    ],
    "offlineNeedsCheckBody": [
      "The server response was not confirmed. This report may already be submitted. Check My Reports before retrying.",
      "Respons pelayan tidak dapat disahkan. Laporan ini mungkin telah dihantar. Semak Laporan saya sebelum mencuba lagi.",
      "\u672a\u80fd\u786e\u8ba4\u670d\u52a1\u5668\u54cd\u5e94\uff0c\u62a5\u544a\u53ef\u80fd\u5df2\u63d0\u4ea4\u3002\u91cd\u8bd5\u524d\u8bf7\u68c0\u67e5\u6211\u7684\u62a5\u544a\u3002",
    ],
    "offlineQueuedBody": [
      "Saved on this device, including any photos. It will be sent when a connection is available while the app is open. It has not received a server report number yet.",
      "Disimpan pada peranti ini bersama foto. Ia akan dihantar apabila sambungan tersedia semasa aplikasi dibuka. Nombor laporan pelayan belum diterima.",
      "\u62a5\u544a\u548c\u7167\u7247\u5df2\u4fdd\u5b58\u5728\u6b64\u8bbe\u5907\u3002\u5e94\u7528\u6253\u5f00\u4e14\u6062\u590d\u7f51\u7edc\u540e\u5c06\u53d1\u9001\uff0c\u76ee\u524d\u8fd8\u6ca1\u6709\u670d\u52a1\u5668\u62a5\u544a\u7f16\u53f7\u3002",
    ],
    "offlineSaved": [
      "Saved on this device",
      "Disimpan pada peranti ini",
      "\u5df2\u4fdd\u5b58\u5728\u6b64\u8bbe\u5907",
    ],
    "offlineRetryTitle": [
      "Retry saved report?",
      "Cuba hantar semula?",
      "\u91cd\u8bd5\u53d1\u9001\u62a5\u544a\uff1f",
    ],
    "offlineRetryUncertain": [
      "Check your submitted reports first. Retrying a report already accepted by the server can create a duplicate. Continue only if it is missing.",
      "Semak laporan yang telah dihantar dahulu. Percubaan semula boleh menghasilkan pendua. Teruskan hanya jika laporan tiada.",
      "\u8bf7\u5148\u68c0\u67e5\u5df2\u63d0\u4ea4\u7684\u62a5\u544a\u3002\u91cd\u8bd5\u53ef\u80fd\u4ea7\u751f\u91cd\u590d\u62a5\u544a\uff0c\u4ec5\u5728\u786e\u8ba4\u62a5\u544a\u4e0d\u5b58\u5728\u540e\u7ee7\u7eed\u3002",
    ],
    "offlineRetryBody": [
      "Try sending this saved report again when connected.",
      "Cuba hantar laporan ini semula apabila bersambung.",
      "\u8fde\u63a5\u7f51\u7edc\u540e\u91cd\u8bd5\u53d1\u9001\u6b64\u62a5\u544a\u3002",
    ],
    "offlineRemoveTitle": [
      "Remove local copy?",
      "Buang salinan tempatan?",
      "\u5220\u9664\u672c\u5730\u526f\u672c\uff1f",
    ],
    "offlineRemoveBody": [
      "This removes the saved report and its photo copies from this device. It does not delete a report already submitted to the server.",
      "Ini membuang laporan dan salinan foto pada peranti ini. Laporan pada pelayan tidak dipadamkan.",
      "\u6b64\u64cd\u4f5c\u4f1a\u5220\u9664\u8bbe\u5907\u4e0a\u4fdd\u5b58\u7684\u62a5\u544a\u548c\u7167\u7247\u526f\u672c\uff0c\u4e0d\u4f1a\u5220\u9664\u670d\u52a1\u5668\u4e0a\u5df2\u63d0\u4ea4\u7684\u62a5\u544a\u3002",
    ],
    "offlineRemove": [
      "Remove local copy",
      "Buang salinan tempatan",
      "\u5220\u9664\u672c\u5730\u526f\u672c",
    ],
    "offlineWaitForSync": [
      "Please wait for the current report upload before signing out.",
      "Sila tunggu penghantaran selesai sebelum log keluar.",
      "\u8bf7\u7b49\u5f85\u5f53\u524d\u62a5\u544a\u4e0a\u4f20\u5b8c\u6210\u540e\u518d\u9000\u51fa\u3002",
    ],
    "offlineSignOutTitle": [
      "Unsent reports on this device",
      "Laporan belum dihantar pada peranti ini",
      "\u6b64\u8bbe\u5907\u4e0a\u6709\u672a\u53d1\u9001\u62a5\u544a",
    ],
    "offlineSignOutBody": [
      "saved report(s) will be removed with their local photos when you sign out. Cancel to keep them and sync first.",
      "laporan dan foto tempatan akan dibuang apabila anda log keluar. Batal untuk menyimpannya dan menyegerak dahulu.",
      "\u4efd\u672c\u5730\u62a5\u544a\u53ca\u7167\u7247\u5c06\u5728\u9000\u51fa\u65f6\u5220\u9664\u3002\u8bf7\u53d6\u6d88\u5e76\u5148\u540c\u6b65\u4ee5\u4fdd\u7559\u3002",
    ],
    "offlineLastSynced": [
      "Last synced",
      "Kali terakhir disegerakkan",
      "\u4e0a\u6b21\u540c\u6b65",
    ],
    "offlineHistoryPartial": [
      "Showing saved reports only. Totals and status updates may be incomplete or out of date.",
      "Hanya laporan tersimpan ditunjukkan. Jumlah dan status mungkin tidak lengkap atau terkini.",
      "\u4ec5\u663e\u793a\u5df2\u4fdd\u5b58\u7684\u62a5\u544a\uff0c\u7edf\u8ba1\u548c\u72b6\u6001\u53ef\u80fd\u4e0d\u5b8c\u6574\u6216\u5df2\u8fc7\u65f6\u3002",
    ],
    "chatQueued": ["Waiting to send", "Menunggu untuk dihantar", "????"],
    "chatSending": ["Sending?", "Sedang menghantar?", "????"],
    "chatNeedsCheck": ["Not confirmed", "Belum disahkan", "????"],
    "chatFailed": ["Failed to send", "Gagal dihantar", "????"],
    "chatRemoveQueued": [
      "Remove unsent message",
      "Buang mesej belum dihantar",
      "???????",
    ],
    "chatQueueRetryBody": [
      "Check the conversation first: this message may already have reached the server. Retry only if it is missing.",
      "Semak perbualan dahulu: mesej ini mungkin sudah diterima pelayan. Cuba semula hanya jika tiada.",
      "????????????????????????????",
    ],
    "chatQueueRemoveBody": [
      "Remove this saved message from this device? This does not delete any message already saved on the server.",
      "Buang mesej tersimpan daripada peranti ini? Mesej yang sudah disimpan di pelayan tidak dipadam.",
      "???????????????????????????",
    ],
    "chatQueueSignOutTitle": [
      "Unsent items on this device",
      "Item belum dihantar pada peranti ini",
      "???????????",
    ],
    "chatQueueSignOutBody": [
      "unsent chat messages will be removed from this device if you sign out.",
      "mesej sembang belum dihantar akan dibuang daripada peranti ini jika anda log keluar.",
      "???????????????????????",
    ],
    "offlineChatQueued": [
      "Offline. Messages will send when the app is open and connected.",
      "Luar talian. Mesej akan dihantar apabila aplikasi dibuka dan disambungkan.",
      "?????????????????",
    ],
    "offlineChatReadOnly": [
      "Offline. You can write a draft; reconnect to send.",
      "Luar talian. Anda boleh menaip draf; sambung semula untuk menghantar.",
      "\u79bb\u7ebf\u3002\u53ef\u4ee5\u7f16\u5199\u8349\u7a3f\uff0c\u8fde\u7f51\u540e\u518d\u53d1\u9001\u3002",
    ],
    "offlinePersonalRankOnly": [
      "Offline: only your last saved position is available. The full leaderboard needs a connection.",
      "Luar talian: hanya kedudukan terakhir anda tersedia. Senarai penuh memerlukan sambungan.",
      "\u79bb\u7ebf\uff1a\u4ec5\u53ef\u663e\u793a\u60a8\u4e0a\u6b21\u4fdd\u5b58\u7684\u6392\u540d\uff0c\u5b8c\u6574\u6392\u884c\u699c\u9700\u8981\u7f51\u7edc\u3002",
    ],
    "offlineMapNotice": [
      "Offline: saved campus locations. Satellite imagery and current incident information may be unavailable.",
      "Luar talian: lokasi kampus tersimpan. Imej satelit dan maklumat kejadian semasa mungkin tidak tersedia.",
      "\u79bb\u7ebf\uff1a\u663e\u793a\u5df2\u4fdd\u5b58\u7684\u6821\u56ed\u5730\u70b9\uff0c\u536b\u661f\u56fe\u50cf\u548c\u6700\u65b0\u4e8b\u4ef6\u4fe1\u606f\u53ef\u80fd\u4e0d\u53ef\u7528\u3002",
    ],
    "continue": ["Continue", "Teruskan", "\u7ee7\u7eed"],
    "reportGps": [
      "Your current position (optional)",
      "Kedudukan semasa anda (pilihan)",
      "\u5f53\u524d\u4f4d\u7f6e\uff08\u53ef\u9009\uff09",
    ],
    "reportGpsHint": [
      "Your current position, separate from the incident location.",
      "Kedudukan semasa anda, berasingan daripada lokasi kejadian.",
      "\u60a8\u7684\u5f53\u524d\u4f4d\u7f6e\uff0c\u4e0e\u4e8b\u4ef6\u5730\u70b9\u5206\u5f00\u3002",
    ],
    "captureGps": [
      "Attach current GPS position",
      "Lampirkan kedudukan GPS semasa",
      "\u6dfb\u52a0\u5f53\u524dGPS\u4f4d\u7f6e",
    ],
    "gpsCapturing": [
      "Getting GPS position...",
      "Mendapatkan kedudukan GPS...",
      "\u6b63\u5728\u83b7\u53d6GPS\u4f4d\u7f6e...",
    ],
    "removeGps": [
      "Remove GPS / submit without it",
      "Buang GPS / hantar tanpanya",
      "\u79fb\u9664GPS\u4f4d\u7f6e",
    ],
    "gpsDenied": [
      "Location permission denied. You can submit without GPS.",
      "Kebenaran lokasi ditolak. Anda boleh menghantar tanpa GPS.",
      "\u4f4d\u7f6e\u6743\u9650\u88ab\u62d2\u7edd\uff0c\u4ecd\u53ef\u4e0d\u5e26GPS\u63d0\u4ea4\u3002",
    ],
    "gpsPermanentlyDenied": [
      "Location permission is disabled in app settings. GPS is optional.",
      "Kebenaran lokasi dimatikan dalam tetapan aplikasi. GPS adalah pilihan.",
      "\u8bf7\u5728\u5e94\u7528\u8bbe\u7f6e\u4e2d\u5f00\u542f\u4f4d\u7f6e\u6743\u9650\uff0cGPS\u4e3a\u53ef\u9009\u9879\u3002",
    ],
    "gpsServiceDisabled": [
      "Device location is switched off. You can submit without GPS.",
      "Lokasi peranti dimatikan. Anda boleh menghantar tanpa GPS.",
      "\u8bbe\u5907\u5b9a\u4f4d\u5df2\u5173\u95ed\uff0c\u4ecd\u53ef\u63d0\u4ea4\u62a5\u544a\u3002",
    ],
    "gpsUnavailable": [
      "GPS could not be obtained. Retry or submit without GPS.",
      "GPS tidak dapat diperoleh. Cuba lagi atau hantar tanpa GPS.",
      "\u65e0\u6cd5\u83b7\u53d6GPS\uff0c\u53ef\u91cd\u8bd5\u6216\u4e0d\u5e26GPS\u63d0\u4ea4\u3002",
    ],
    "gpsMocked": [
      "Simulated GPS cannot be attached. You can submit without GPS.",
      "GPS simulasi tidak boleh dilampirkan. Anda boleh menghantar tanpa GPS.",
      "\u4e0d\u80fd\u6dfb\u52a0\u6a21\u62dfGPS\uff0c\u53ef\u4e0d\u5e26GPS\u63d0\u4ea4\u3002",
    ],
    "gpsExpired": [
      "Your GPS reading is over 5 minutes old. Capture it again or remove it.",
      "Bacaan GPS melebihi 5 minit. Dapatkan semula atau buangnya.",
      "GPS\u5b9a\u4f4d\u5df2\u8d85\u8fc75\u5206\u949f\uff0c\u8bf7\u91cd\u65b0\u83b7\u53d6\u6216\u79fb\u9664\u3002",
    ],
    "refreshPhotos": [
      "Refresh photos",
      "Muat semula foto",
      "\u5237\u65b0\u7167\u7247",
    ],
    "viewPhoto": ["View photo", "Lihat foto", "\u67e5\u770b\u7167\u7247"],
    "attachmentLoadFailed": [
      "Photos could not be loaded. Please retry.",
      "Foto tidak dapat dimuatkan. Sila cuba lagi.",
      "\u65e0\u6cd5\u52a0\u8f7d\u7167\u7247\uff0c\u8bf7\u91cd\u8bd5\u3002",
    ],
    "forgotPassword": [
      "Forgot password?",
      "Lupa kata laluan?",
      "\u5fd8\u8bb0\u5bc6\u7801\uff1f",
    ],
    "resetEmailIntro": [
      "Enter your account email to request a password reset link.",
      "Masukkan e-mel akaun untuk meminta pautan tetapan semula kata laluan.",
      "\u8f93\u5165\u8d26\u6237\u90ae\u7bb1\u4ee5\u83b7\u53d6\u5bc6\u7801\u91cd\u7f6e\u94fe\u63a5\u3002",
    ],
    "resetEmailSent": [
      "If the account is eligible, a reset email has been sent. Check your inbox and spam folder.",
      "Jika akaun layak, e-mel tetapan semula telah dihantar. Semak peti masuk dan folder spam.",
      "\u5982\u8d26\u6237\u7b26\u5408\u6761\u4ef6\uff0c\u91cd\u7f6e\u90ae\u4ef6\u5df2\u53d1\u9001\u3002\u8bf7\u68c0\u67e5\u6536\u4ef6\u7bb1\u548c\u5783\u573e\u90ae\u4ef6\u3002",
    ],
    "recoveryEmailInvalid": [
      "Enter a valid email address.",
      "Masukkan alamat e-mel yang sah.",
      "\u8bf7\u8f93\u5165\u6709\u6548\u90ae\u7bb1\u3002",
    ],
    "recoveryRequestFailed": [
      "The reset request could not be sent. Please try again later.",
      "Permintaan tetapan semula tidak dapat dihantar. Sila cuba lagi nanti.",
      "\u65e0\u6cd5\u53d1\u9001\u91cd\u7f6e\u8bf7\u6c42\uff0c\u8bf7\u7a0d\u540e\u91cd\u8bd5\u3002",
    ],
    "sendResetEmail": [
      "Send reset email",
      "Hantar e-mel tetapan semula",
      "\u53d1\u9001\u91cd\u7f6e\u90ae\u4ef6",
    ],
    "resetPassword": [
      "Reset password",
      "Tetapkan semula kata laluan",
      "\u91cd\u7f6e\u5bc6\u7801",
    ],
    "resetPasswordIntro": [
      "Choose a new password with at least 8 characters.",
      "Pilih kata laluan baharu sekurang-kurangnya 8 aksara.",
      "\u8bf7\u8bbe\u7f6e\u81f3\u5c118\u4e2a\u5b57\u7b26\u7684\u65b0\u5bc6\u7801\u3002",
    ],
    "confirmNewPassword": [
      "Confirm new password",
      "Sahkan kata laluan baharu",
      "\u786e\u8ba4\u65b0\u5bc6\u7801",
    ],
    "recoveryPasswordInvalid": [
      "Use at least 8 characters.",
      "Gunakan sekurang-kurangnya 8 aksara.",
      "\u81f3\u5c11\u9700\u89818\u4e2a\u5b57\u7b26\u3002",
    ],
    "recoveryPasswordMismatch": [
      "Passwords must match.",
      "Kata laluan mesti sepadan.",
      "\u4e24\u6b21\u5bc6\u7801\u5fc5\u987b\u76f8\u540c\u3002",
    ],
    "passwordResetDone": [
      "Password updated. Sign in with your new password.",
      "Kata laluan dikemas kini. Log masuk dengan kata laluan baharu.",
      "\u5bc6\u7801\u5df2\u66f4\u65b0\uff0c\u8bf7\u4f7f\u7528\u65b0\u5bc6\u7801\u767b\u5f55\u3002",
    ],
    "recoveryUpdateFailed": [
      "The recovery session may have expired, or the update failed. Please retry or request a new reset email.",
      "Sesi pemulihan mungkin tamat atau kemas kini gagal. Cuba lagi atau minta e-mel tetapan semula baharu.",
      "\u6062\u590d\u4f1a\u8bdd\u53ef\u80fd\u5df2\u8fc7\u671f\u6216\u66f4\u65b0\u5931\u8d25\uff0c\u8bf7\u91cd\u8bd5\u6216\u91cd\u65b0\u8bf7\u6c42\u90ae\u4ef6\u3002",
    ],
    "campusMapTitle": [
      "UTS Campus Map",
      "Peta Kampus UTS",
      "UTS\u6821\u56ed\u5730\u56fe",
    ],
    "refreshMap": [
      "Refresh map",
      "Muat semula peta",
      "\u5237\u65b0\u5730\u56fe",
    ],
    "mapCheckingLocation": [
      "Checking location access...",
      "Menyemak akses lokasi...",
      "\u6b63\u5728\u68c0\u67e5\u4f4d\u7f6e\u6743\u9650...",
    ],
    "mapLocationOff": [
      "Location is switched off. You can still browse campus pins.",
      "Lokasi dimatikan. Anda masih boleh melihat pin kampus.",
      "\u5b9a\u4f4d\u5df2\u5173\u95ed\uff0c\u4ecd\u53ef\u67e5\u770b\u6821\u56ed\u6807\u8bb0\u3002",
    ],
    "mapLocationDenied": [
      "Location permission was denied. You can still browse the map.",
      "Kebenaran lokasi ditolak. Anda masih boleh melihat peta.",
      "\u4f4d\u7f6e\u6743\u9650\u88ab\u62d2\u7edd\uff0c\u4ecd\u53ef\u6d4f\u89c8\u5730\u56fe\u3002",
    ],
    "mapLocationPermanent": [
      "Enable location permission in app settings to show your position.",
      "Aktifkan kebenaran lokasi dalam tetapan aplikasi untuk menunjukkan kedudukan anda.",
      "\u8bf7\u5728\u5e94\u7528\u8bbe\u7f6e\u4e2d\u5f00\u542f\u4f4d\u7f6e\u6743\u9650\u3002",
    ],
    "mapLocationUnavailable": [
      "Your location is unavailable. Campus pins are still available.",
      "Lokasi anda tidak tersedia. Pin kampus masih boleh dilihat.",
      "\u65e0\u6cd5\u83b7\u53d6\u5f53\u524d\u4f4d\u7f6e\uff0c\u4ecd\u53ef\u67e5\u770b\u6821\u56ed\u6807\u8bb0\u3002",
    ],
    "mapLocationPaused": [
      "Location updates are paused.",
      "Kemas kini lokasi dijeda.",
      "\u4f4d\u7f6e\u66f4\u65b0\u5df2\u6682\u505c\u3002",
    ],
    "mapOutsideCampus": [
      "Not In Campus Area",
      "Di Luar Kawasan Kampus",
      "\u4e0d\u5728\u6821\u56ed\u8303\u56f4\u5185",
    ],
    "mapLoading": [
      "Loading campus map...",
      "Memuatkan peta kampus...",
      "\u6b63\u5728\u52a0\u8f7d\u6821\u56ed\u5730\u56fe...",
    ],
    "mapLoadFailed": [
      "Campus map data could not be loaded. Please try again.",
      "Data peta kampus tidak dapat dimuatkan. Sila cuba lagi.",
      "\u65e0\u6cd5\u52a0\u8f7d\u6821\u56ed\u5730\u56fe\uff0c\u8bf7\u91cd\u8bd5\u3002",
    ],
    "mapRefreshFailed": [
      "Map updates could not be loaded. Showing last loaded data.",
      "Kemas kini peta tidak dapat dimuatkan. Memaparkan data terakhir.",
      "\u65e0\u6cd5\u66f4\u65b0\u5730\u56fe\uff0c\u663e\u793a\u4e0a\u6b21\u52a0\u8f7d\u7684\u6570\u636e\u3002",
    ],
    "mapNoPins": [
      "No campus locations are available yet.",
      "Belum ada lokasi kampus tersedia.",
      "\u6682\u65e0\u6821\u56ed\u4f4d\u7f6e\u3002",
    ],
    "mapShowReports": [
      "View reports",
      "Lihat laporan",
      "\u67e5\u770b\u62a5\u544a",
    ],
    "mapReport": ["Report here", "Lapor di sini", "\u5728\u6b64\u62a5\u544a"],
    "mapNoReports": [
      "No reports for this section yet.",
      "Belum ada laporan untuk bahagian ini.",
      "\u6b64\u533a\u57df\u6682\u65e0\u62a5\u544a\u3002",
    ],
    "mapUnsolved": ["Unsolved", "Belum selesai", "\u672a\u89e3\u51b3"],
    "emergencyServices": [
      "Malaysia emergency services",
      "Perkhidmatan kecemasan Malaysia",
      "\u9a6c\u6765\u897f\u4e9a\u7d27\u6025\u670d\u52a1",
    ],
    "emergencyContactDetails": [
      "Police, fire and ambulance emergency line",
      "Talian kecemasan polis, bomba dan ambulans",
      "\u8b66\u5bdf\u3001\u6d88\u9632\u548c\u6025\u6551\u70ed\u7ebf",
    ],
    "campusSecurityOffice": [
      "UTS Maintenance and Security office",
      "Pejabat Penyelenggaraan dan Keselamatan UTS",
      "UTS\u7ef4\u62a4\u4e0e\u5b89\u5168\u529e\u516c\u5ba4",
    ],
    "campusSafetyOffice": [
      "UTS Safety, Health and Environment office",
      "Pejabat Keselamatan, Kesihatan dan Alam Sekitar UTS",
      "UTS\u5b89\u5168\u3001\u5065\u5eb7\u4e0e\u73af\u5883\u529e\u516c\u5ba4",
    ],
    "campusOfficePublished": [
      "Office contact published by UTS in 2024; not a confirmed 24-hour emergency line.",
      "Nombor pejabat diterbitkan oleh UTS pada 2024; bukan talian kecemasan 24 jam yang disahkan.",
      "UTS\u4e8e2024\u5e74\u516c\u5e03\u7684\u529e\u516c\u7535\u8bdd\uff0c\u975e\u5df2\u786e\u8ba4\u768424\u5c0f\u65f6\u7d27\u6025\u70ed\u7ebf\u3002",
    ],
    "contactSource": [
      "Official source",
      "Sumber rasmi",
      "\u5b98\u65b9\u6765\u6e90",
    ],
    "openDialer": [
      "Open phone dialer",
      "Buka pendail telefon",
      "\u6253\u5f00\u7535\u8bdd\u62e8\u53f7\u754c\u9762",
    ],

    "reportTitleLabel": [
      "Incident title",
      "Tajuk insiden",
      "\u4e8b\u4ef6\u6807\u9898",
    ],
    "reportFormIntro": [
      "Describe what happened and where. Choose the category that best fits.",
      "Terangkan kejadian dan lokasinya. Pilih kategori yang sesuai.",
      "\u8bf7\u63cf\u8ff0\u4e8b\u4ef6\u53ca\u5730\u70b9\uff0c\u5e76\u9009\u62e9\u7c7b\u522b\u3002",
    ],
    "reportFieldRequired": [
      "This field is required.",
      "Ruangan ini wajib diisi.",
      "\u6b64\u9879\u4e3a\u5fc5\u586b\u9879\u3002",
    ],
    "reportInvalidField": [
      "Check the length and remove unsupported characters.",
      "Semak panjang teks dan buang aksara yang tidak disokong.",
      "\u8bf7\u68c0\u67e5\u957f\u5ea6\u5e76\u5220\u9664\u65e0\u6548\u5b57\u7b26\u3002",
    ],
    "confirmReportTitle": [
      "Submit this report?",
      "Hantar laporan ini?",
      "\u63d0\u4ea4\u6b64\u62a5\u544a\uff1f",
    ],
    "confirmReportBody": [
      "Confirm that these details are accurate. Submit this incident only once.",
      "Pastikan butiran ini tepat. Hantar insiden ini sekali sahaja.",
      "\u8bf7\u786e\u8ba4\u4fe1\u606f\u51c6\u786e\uff0c\u4ec5\u63d0\u4ea4\u4e00\u6b21\u3002",
    ],
    "confirmReportRetry": [
      "The previous submission may already be saved. Check My Reports first. Submit again only if it is missing.",
      "Laporan terdahulu mungkin sudah disimpan. Semak Laporan Saya dahulu. Hantar semula hanya jika tiada.",
      "\u4e0a\u6b21\u63d0\u4ea4\u53ef\u80fd\u5df2\u4fdd\u5b58\u3002\u8bf7\u5148\u68c0\u67e5\u6211\u7684\u62a5\u544a\uff0c\u4ec5\u5728\u672a\u627e\u5230\u65f6\u91cd\u65b0\u63d0\u4ea4\u3002",
    ],
    "submitReport": [
      "Submit report",
      "Hantar laporan",
      "\u63d0\u4ea4\u62a5\u544a",
    ],
    "reviewSubmitReport": [
      "Review and submit",
      "Semak dan hantar",
      "\u786e\u8ba4\u5e76\u63d0\u4ea4",
    ],
    "reportSubmitting": [
      "Submitting...",
      "Sedang menghantar...",
      "\u6b63\u5728\u63d0\u4ea4...",
    ],
    "reportSubmitted": [
      "Report submitted",
      "Laporan dihantar",
      "\u62a5\u544a\u5df2\u63d0\u4ea4",
    ],
    "reportDone": ["Done", "Selesai", "\u5b8c\u6210"],
    "reportCategoryLoadFailed": [
      "Categories could not be loaded. Please retry.",
      "Kategori tidak dapat dimuatkan. Sila cuba lagi.",
      "\u65e0\u6cd5\u52a0\u8f7d\u7c7b\u522b\uff0c\u8bf7\u91cd\u8bd5\u3002",
    ],
    "reportNoCategories": [
      "No report categories are available. Please try again later.",
      "Tiada kategori laporan tersedia. Sila cuba lagi nanti.",
      "\u6682\u65e0\u53ef\u7528\u7c7b\u522b\uff0c\u8bf7\u7a0d\u540e\u91cd\u8bd5\u3002",
    ],
    "reportChangeLocation": [
      "Use a different location",
      "Gunakan lokasi lain",
      "\u4f7f\u7528\u5176\u4ed6\u5730\u70b9",
    ],
    "reportSafetyHint": [
      "In immediate danger, contact emergency services. Avoid unnecessary personal details.",
      "Jika dalam bahaya segera, hubungi perkhidmatan kecemasan. Elakkan butiran peribadi yang tidak diperlukan.",
      "\u5982\u6709\u7d27\u6025\u5371\u9669\uff0c\u8bf7\u8054\u7cfb\u7d27\u6025\u670d\u52a1\u3002\u8bf7\u52ff\u63d0\u4f9b\u4e0d\u5fc5\u8981\u7684\u4e2a\u4eba\u4fe1\u606f\u3002",
    ],
    "rankingOneVerified": [
      "1 verified contribution",
      "1 sumbangan disahkan",
      "1 \u9879\u5df2\u6838\u5b9e\u8d21\u732e",
    ],
    "rankingPosition": [
      "YOUR POSITION",
      "KEDUDUKAN ANDA",
      "\u60a8\u7684\u6392\u540d",
    ],
    "rankingVerified": [
      "verified contributions",
      "sumbangan disahkan",
      "\u9879\u5df2\u6838\u5b9e\u8d21\u732e",
    ],
    "rankingContributors": ["Contributors", "Penyumbang", "\u8d21\u732e\u8005"],
    "rankingThisMonth": ["This month", "Bulan ini", "\u672c\u6708"],
    "adminAuthTagline": [
      "Campus safety, together.",
      "Keselamatan kampus, bersama.",
      "\u643a\u624b\u5b88\u62a4\u6821\u56ed\u5b89\u5168\u3002",
    ],
    "reportSubmissionUnconfirmed": [
      "We could not confirm submission. Your report may already be saved. Check My Reports before submitting again.",
      "Penghantaran tidak dapat disahkan. Laporan mungkin sudah disimpan. Semak Laporan Saya sebelum menghantar semula.",
      "\u65e0\u6cd5\u786e\u8ba4\u63d0\u4ea4\u7ed3\u679c\uff0c\u62a5\u544a\u53ef\u80fd\u5df2\u4fdd\u5b58\u3002\u91cd\u65b0\u63d0\u4ea4\u524d\u8bf7\u68c0\u67e5\u6211\u7684\u62a5\u544a\u3002",
    ],
    "discardReportBody": [
      "Your report draft has not been submitted. Discard it?",
      "Draf laporan anda belum dihantar. Buang draf ini?",
      "\u62a5\u544a\u8349\u7a3f\u5c1a\u672a\u63d0\u4ea4\uff0c\u662f\u5426\u653e\u5f03\uff1f",
    ],

    "takePhoto": ["Take photo", "Ambil foto", "\u62cd\u7167"],
    "profilePhoto": ["Profile photo", "Foto profil", "??"],
    "changeProfilePhoto": ["Change photo", "Tukar foto", "????"],
    "removeProfilePhoto": ["Remove photo", "Buang foto", "????"],
    "removeProfilePhotoBody": [
      "Remove your profile photo and use your initials instead?",
      "Buang foto profil dan gunakan huruf awal nama anda?",
      "?????????????",
    ],
    "profilePhotoUpdated": [
      "Profile photo updated.",
      "Foto profil dikemas kini.",
      "??????",
    ],
    "preparingProfilePhoto": [
      "Preparing photo...",
      "Menyediakan foto...",
      "\u6b63\u5728\u51c6\u5907\u7167\u7247...",
    ],
    "profilePhotoHint": [
      "JPG, PNG or WebP ? Up to 5 MB. Review your photo, then tap Save changes.",
      "JPG, PNG atau WebP ? Maksimum 5 MB. Semak foto, kemudian ketik Simpan perubahan.",
      "JPG?PNG ? WebP ? ?? 5 MB???????????",
    ],
    "undoProfilePhoto": ["Undo photo change", "Batal perubahan foto", "??????"],
    "avatarPartialSave": [
      "Your profile details were saved, but the photo update was not confirmed. Retry or reopen your profile to check.",
      "Butiran profil disimpan, tetapi kemas kini foto tidak dapat disahkan. Cuba lagi atau buka semula profil untuk semak.",
      "?????????????????????????????????",
    ],
    "avatarCameraPermission": [
      "Allow camera access in your device settings, then try again.",
      "Benarkan akses kamera dalam tetapan peranti, kemudian cuba lagi.",
      "???????????????????",
    ],
    "avatarCameraUnavailable": [
      "No camera is available on this device. Choose from your gallery instead.",
      "Tiada kamera pada peranti ini. Pilih foto dari galeri.",
      "?????????????????",
    ],
    "avatarPickerBusy": [
      "Another photo picker is open. Close it and try again.",
      "Pemilih foto lain sedang dibuka. Tutup dan cuba lagi.",
      "???????????????????",
    ],
    "avatarInvalid": [
      "Choose a valid JPG, PNG or WebP image up to 5 MB.",
      "Pilih imej JPG, PNG atau WebP yang sah sehingga 5 MB.",
      "?????? 5 MB ??? JPG?PNG ? WebP ???",
    ],
    "avatarPermission": [
      "Allow photo access in your device settings, then try again.",
      "Benarkan akses foto dalam tetapan peranti, kemudian cuba lagi.",
      "???????????????????",
    ],
    "avatarPickError": [
      "Could not open your photos. Please try again.",
      "Tidak dapat membuka foto. Sila cuba lagi.",
      "???????????",
    ],
    "avatarSaveError": [
      "Could not confirm the photo update. Reopen your profile to check, or try again.",
      "Kemas kini foto tidak dapat disahkan. Buka semula profil untuk semak atau cuba lagi.",
      "?????????????????????????",
    ],
    "avatarConnectionRequired": [
      "Photo saving is unavailable. Sign in again and retry.",
      "Simpanan foto tidak tersedia. Log masuk semula dan cuba lagi.",
      "????????????????",
    ],
    "chooseGallery": [
      "Choose from gallery",
      "Pilih dari galeri",
      "\u4ece\u76f8\u518c\u9009\u62e9",
    ],
    'chatDepartmentSupport': [
      'Department support',
      'Sokongan jabatan',
      '\u90e8\u95e8\u652f\u6301',
    ],
    'chatDepartmentfacilities': [
      'Buildings, lights and maintenance',
      'Bangunan, lampu dan penyelenggaraan',
      '\u5efa\u7b51\u3001\u7167\u660e\u4e0e\u7ef4\u4fee',
    ],
    'chatDepartmentcleaner': [
      'Cleanliness and waste',
      'Kebersihan dan sampah',
      '\u6e05\u6d01\u4e0e\u5e9f\u5f03\u7269',
    ],
    'chatDepartmentparking': [
      'Parking-related concerns',
      'Urusan tempat letak kereta',
      '\u505c\u8f66\u76f8\u5173\u95ee\u9898',
    ],
    'chatDepartmentsecurity': [
      'Campus security assistance',
      'Bantuan keselamatan kampus',
      '\u6821\u56ed\u5b89\u4fdd\u534f\u52a9',
    ],
    'communityTab': ["Community", "Komuniti", "\u793e\u533a"],
    'supportTab': ["Support", "Sokongan", "\u652f\u6301"],
    'communityAudience': [
      "Campus community",
      "Komuniti kampus",
      "\u6821\u56ed\u793e\u533a",
    ],
    'chooseDepartment': [
      "Choose a department",
      "Pilih jabatan",
      "\u9009\u62e9\u90e8\u95e8",
    ],
    'chooseDepartmentBody': [
      "Start a private conversation with the department that can help. For immediate danger, use campus emergency contacts.",
      "Mulakan perbualan peribadi dengan jabatan yang boleh membantu. Untuk bahaya segera, gunakan talian kecemasan kampus.",
      "\u9009\u62e9\u90e8\u95e8\uff0c\u5f00\u59cb\u79c1\u4eba\u652f\u6301\u5bf9\u8bdd\u3002\u5982\u6709\u7d27\u6025\u5371\u9669\uff0c\u8bf7\u8054\u7cfb\u7d27\u6025\u670d\u52a1\u3002",
    ],
    'privateSupportAudience': [
      "Private conversation with department admins",
      "Perbualan peribadi dengan pentadbir jabatan",
      "\u4e0e\u90e8\u95e8\u7ba1\u7406\u5458\u7684\u79c1\u4eba\u5bf9\u8bdd",
    ],
    'facilitiesSupport': ["Facilities", "Kemudahan", "\u8bbe\u65bd"],
    'cleanerSupport': ["Cleaning", "Pembersihan", "\u6e05\u6d01"],
    'parkingSupport': ["Parking", "Tempat letak kereta", "\u505c\u8f66"],
    'securitySupport': ["Security", "Keselamatan", "\u4fdd\u5b89"],
    'chatConnecting': [
      'Connecting live updates...',
      'Menyambung kemas kini langsung...',
      '正在连接实时更新...',
    ],
    'chatLive': [
      'Live updates connected',
      'Kemas kini langsung disambungkan',
      '实时更新已连接',
    ],
    'chatLiveInterrupted': [
      'Live updates interrupted',
      'Kemas kini langsung terganggu',
      '实时更新已中断',
    ],
    'chatLivePaused': [
      'Live updates paused',
      'Kemas kini langsung dijeda',
      '实时更新已暂停',
    ],
    'loadOlderMessages': [
      "Load older messages",
      "Muatkan mesej terdahulu",
      "\u52a0\u8f7d\u8f83\u65e9\u7684\u6d88\u606f",
    ],
    'loadingOlderMessages': [
      "Loading older messages...",
      "Memuatkan mesej lama...",
      "\u6b63\u5728\u52a0\u8f7d\u8f83\u65e9\u7684\u6d88\u606f\u2026",
    ],
    'retryOlderMessages': [
      "Could not load older messages \u00b7 Retry",
      "Tidak dapat memuatkan mesej lama \u00b7 Cuba lagi",
      "\u65e0\u6cd5\u52a0\u8f7d\u8f83\u65e9\u7684\u6d88\u606f \u00b7 \u91cd\u8bd5",
    ],

    'refresh': ["Refresh", "Muat semula", "\u5237\u65b0"],
    'rankingScope': [
      "Top 20 students \u00b7 Your rank is shown separately",
      "20 pelajar teratas \u00b7 Kedudukan anda dipaparkan berasingan",
      "\u524d20\u540d\u5b66\u751f \u00b7 \u60a8\u7684\u6392\u540d\u5355\u72ec\u663e\u793a",
    ],
    'parking': ["Parking", "Tempat letak kereta", "\u505c\u8f66"],
    'security': ["Security", "Keselamatan", "\u4fdd\u5b89"],
    'displayName': ["Display name", "Nama paparan", "\u663e\u793a\u540d\u79f0"],
    'authSetupRequired': [
      "Sign-in is unavailable. Check the app connection settings and restart.",
      "Log masuk tidak tersedia. Semak tetapan sambungan aplikasi dan mulakan semula.",
      "\u6682\u65f6\u65e0\u6cd5\u767b\u5f55\uff0c\u8bf7\u68c0\u67e5\u5e94\u7528\u8fde\u63a5\u8bbe\u7f6e\u5e76\u91cd\u65b0\u542f\u52a8\u3002",
    ],
    'authConfirmEmail': [
      "Confirm your email before signing in.",
      "Sahkan e-mel sebelum log masuk.",
      "\u8bf7\u5148\u786e\u8ba4\u60a8\u7684\u90ae\u7bb1\uff0c\u518d\u767b\u5f55\u3002",
    ],
    'authInvalidCredentials': [
      "Email or password is incorrect.",
      "E-mel atau kata laluan tidak betul.",
      "\u90ae\u7bb1\u6216\u5bc6\u7801\u4e0d\u6b63\u786e\u3002",
    ],
    'authRateLimited': [
      "Too many attempts. Please try again later.",
      "Terlalu banyak cubaan. Cuba lagi kemudian.",
      "\u5c1d\u8bd5\u6b21\u6570\u8fc7\u591a\uff0c\u8bf7\u7a0d\u540e\u518d\u8bd5\u3002",
    ],
    'authProfileMissing': [
      "Your account profile is unavailable. Please contact campus support.",
      "Profil akaun tidak tersedia. Hubungi sokongan kampus.",
      "\u65e0\u6cd5\u83b7\u53d6\u8d26\u6237\u8d44\u6599\uff0c\u8bf7\u8054\u7cfb\u6821\u56ed\u652f\u6301\u3002",
    ],
    'studentAccountRequired': [
      "Please use a student account for this app.",
      "Sila gunakan akaun pelajar untuk aplikasi ini.",
      "\u8bf7\u4f7f\u7528\u5b66\u751f\u8d26\u6237\u767b\u5f55\u6b64\u5e94\u7528\u3002",
    ],
    'signupFailed': [
      "Could not create your account. Check your connection and try again.",
      "Akaun tidak dapat dicipta. Semak sambungan dan cuba lagi.",
      "\u65e0\u6cd5\u521b\u5efa\u8d26\u6237\uff0c\u8bf7\u68c0\u67e5\u7f51\u7edc\u8fde\u63a5\u540e\u91cd\u8bd5\u3002",
    ],
    'emailHint': [
      "Enter your email address",
      "Masukkan alamat e-mel",
      "\u8f93\u5165\u60a8\u7684\u90ae\u7bb1\u5730\u5740",
    ],
    'emailInvalid': [
      "Enter a valid email address.",
      "Masukkan alamat e-mel yang sah.",
      "\u8bf7\u8f93\u5165\u6709\u6548\u7684\u90ae\u7bb1\u5730\u5740\u3002",
    ],
    'createStudentAccount': [
      "Create a student account",
      "Cipta akaun pelajar",
      "\u521b\u5efa\u5b66\u751f\u8d26\u6237",
    ],
    'signUp': ["Create account", "Cipta akaun", "\u521b\u5efa\u8d26\u6237"],
    'signingUp': [
      "Creating account...",
      "Mencipta akaun...",
      "\u6b63\u5728\u521b\u5efa\u8d26\u6237\u2026",
    ],
    'publicAlias': [
      "Public alias",
      "Nama samaran awam",
      "\u516c\u5f00\u6635\u79f0",
    ],
    'publicAliasHint': [
      "Choose a nickname. Avoid student IDs or personal details.",
      "Pilih nama samaran. Elakkan ID pelajar atau butiran peribadi.",
      "\u9009\u62e9\u6635\u79f0\uff0c\u907f\u514d\u4f7f\u7528\u5b66\u53f7\u6216\u4e2a\u4eba\u4fe1\u606f\u3002",
    ],
    'confirmPassword': [
      "Confirm password",
      "Sahkan kata laluan",
      "\u786e\u8ba4\u5bc6\u7801",
    ],
    'passwordMismatch': [
      "Passwords must match.",
      "Kata laluan mesti sepadan.",
      "\u4e24\u6b21\u8f93\u5165\u7684\u5bc6\u7801\u5fc5\u987b\u4e00\u81f4\u3002",
    ],
    'passwordTooShort': [
      "Use at least 8 characters.",
      "Gunakan sekurang-kurangnya 8 aksara.",
      "\u5bc6\u7801\u81f3\u5c11\u9700\u89818\u4e2a\u5b57\u7b26\u3002",
    ],
    'confirmationTitle': [
      "Check your email",
      "Semak e-mel anda",
      "\u8bf7\u67e5\u6536\u90ae\u4ef6",
    ],
    'confirmationBody': [
      "If this address is eligible, a confirmation email will arrive. Open its link, then return here to sign in. If you already have an account, sign in instead.",
      "Jika alamat ini layak, e-mel pengesahan akan dihantar. Buka pautannya, kemudian kembali untuk log masuk. Jika sudah mempunyai akaun, terus log masuk.",
      "\u5982\u679c\u8be5\u90ae\u7bb1\u7b26\u5408\u6ce8\u518c\u6761\u4ef6\uff0c\u60a8\u5c06\u6536\u5230\u786e\u8ba4\u94fe\u63a5\u3002\u8bf7\u67e5\u6536\u90ae\u4ef6\u5e76\u6309\u7167\u63d0\u793a\u64cd\u4f5c\u3002",
    ],
    'backToLogin': [
      "Back to sign in",
      "Kembali ke log masuk",
      "\u8fd4\u56de\u767b\u5f55",
    ],
    'restoringSession': [
      "Restoring session...",
      "Memulihkan sesi...",
      "\u6b63\u5728\u6062\u590d\u767b\u5f55\u72b6\u6001\u2026",
    ],
    'sessionRestoreFailed': [
      "Could not restore your session. Check your connection and retry.",
      "Sesi tidak dapat dipulihkan. Semak sambungan dan cuba lagi.",
      "\u65e0\u6cd5\u6062\u590d\u767b\u5f55\u72b6\u6001\uff0c\u8bf7\u68c0\u67e5\u7f51\u7edc\u8fde\u63a5\u540e\u91cd\u8bd5\u3002",
    ],
    'authFeaturePending': [
      "This page is not connected yet. Your account is signed in.",
      "Halaman ini belum disambungkan. Akaun anda telah dilog masuk.",
      "\u6b64\u9875\u9762\u5c1a\u672a\u8fde\u63a5\uff0c\u60a8\u7684\u8d26\u6237\u5df2\u767b\u5f55\u3002",
    ],
    'fieldRequired': [
      "Please enter a valid value.",
      "Sila masukkan nilai yang sah.",
      "\u8bf7\u8f93\u5165\u6709\u6548\u7684\u5185\u5bb9\u3002",
    ],

    'campusTagline': [
      'A safer campus, together.',
      'Kampus lebih selamat, bersama.',
      '携手共建安全校园。',
    ],
    'loginWelcome': ['Welcome back', 'Selamat kembali', '欢迎回来'],
    'loginCaption': [
      "Sign in to your campus account.",
      "Log masuk ke akaun kampus anda.",
      "\u767b\u5f55\u60a8\u7684\u6821\u56ed\u8d26\u6237\u3002",
    ],
    'languageIntro': [
      "Choose your app language",
      "Pilih bahasa aplikasi",
      "\u9009\u62e9\u5e94\u7528\u8bed\u8a00",
    ],
    'languageIntroBody': [
      'Choose your preferred language.',
      'Pilih bahasa pilihan anda.',
      '选择您的首选语言。',
    ],
    'languageFooter': [
      'Changes apply across CampusSafe.',
      'Perubahan digunakan di seluruh CampusSafe.',
      '更改将应用于整个 CampusSafe。',
    ],
    'contactsTitle': ['Campus contacts', 'Hubungan kampus', '校园联系方式'],
    'communitySubtitle': [
      'Connect, share updates and keep our campus safe.',
      'Berhubung, kongsi perkembangan dan jaga keselamatan kampus.',
      '交流近况，共同维护校园安全。',
    ],
    'attachmentUnavailable': [
      'Preview unavailable',
      'Pratonton tidak tersedia',
      '暂无法预览',
    ],
    'identifierHint': [
      'Enter email or student ID',
      'Masukkan e-mel atau ID pelajar',
      '输入邮箱或学号',
    ],
    'passwordHint': ['Enter password', 'Masukkan kata laluan', '输入密码'],
    'phoneHint': ['Enter phone number', 'Masukkan nombor telefon', '输入电话号码'],
    'programmeHint': [
      'Enter programme or course',
      'Masukkan program atau kursus',
      '输入专业或课程',
    ],
    'reportActionSubtitle': [
      'Tell us what needs attention',
      'Maklumkan isu yang perlu perhatian',
      '\u544a\u8bc9\u6211\u4eec\u9700\u8981\u5173\u6ce8\u7684\u95ee\u9898',
    ],
    'compactCommunity': ['Community', 'Komuniti', '\u793e\u533a'],
    'compactReports': [
      'My reports',
      'Laporan saya',
      '\u6211\u7684\u62a5\u544a',
    ],
    'compactRanking': ['Ranking', 'Kedudukan', '\u6392\u884c\u699c'],
    'compactPreferences': [
      'Preferences',
      'Keutamaan',
      '\u504f\u597d\u8bbe\u7f6e',
    ],
    'compactLanguage': ['Language', 'Bahasa', '\u8bed\u8a00'],
    'compactSystem': ['System', 'Sistem', '\u7cfb\u7edf'],
    'referenceReportsSubtitle': [
      "Your reports, clearly tracked.",
      "Ikuti laporan anda dan fahami kemajuannya.",
      "\u67e5\u770b\u60a8\u7684\u62a5\u544a\u5e76\u4e86\u89e3\u5904\u7406\u8fdb\u5ea6\u3002",
    ],
    'referenceRankingSubtitle': [
      "Recognising constructive contributions.",
      "Menghargai sumbangan membina yang disahkan.",
      "\u8ba4\u53ef\u7ecf\u8fc7\u6838\u5b9e\u7684\u5efa\u8bbe\u6027\u8d21\u732e\u3002",
    ],
    'referenceStudentAccount': ['Student account', 'Akaun pelajar', '学生账户'],
    'referenceRecentActivity': [
      "Recent activity",
      "Kemas kini laporan terkini",
      "\u6700\u65b0\u62a5\u544a\u52a8\u6001",
    ],
    'referenceSubmitted': [
      "Reports submitted",
      "Dihantar",
      "\u5df2\u63d0\u4ea4",
    ],
    'referenceResolved': ["resolved", "Diselesaikan", "\u5df2\u89e3\u51b3"],
    'referenceFormula': [
      "Resolved \u00f7 submitted \u00d7 100",
      "Diselesaikan \u00f7 dihantar \u00d7 100",
      "\u5df2\u89e3\u51b3 \u00f7 \u5df2\u63d0\u4ea4 \u00d7 100",
    ],
    'referenceRules': ['Rules', 'Peraturan', '规则'],
    'referenceViewReports': [
      "View reports",
      "Laporan Saya",
      "\u6211\u7684\u62a5\u544a",
    ],
    'referenceLatestReport': [
      "Latest report",
      "Kemas kini laporan terkini",
      "\u6700\u65b0\u62a5\u544a\u52a8\u6001",
    ],
    'referencePoints': ["pts", "mata", "\u79ef\u5206"],
    'referencePointsCaption': [
      "Verified, constructive contributions.",
      "Menghargai sumbangan membina yang disahkan.",
      "\u8ba4\u53ef\u7ecf\u8fc7\u6838\u5b9e\u7684\u5efa\u8bbe\u6027\u8d21\u732e\u3002",
    ],
    'referenceMapTitle': [
      "Your campus, connected",
      "Kampus anda sepintas lalu",
      "\u6821\u56ed\u6982\u89c8",
    ],
    'referenceMapCaption': [
      "Map integration coming soon",
      "Peta interaktif akan tersedia selepas integrasi kampus.",
      "\u4ea4\u4e92\u5730\u56fe\u5c06\u5728\u6821\u56ed\u670d\u52a1\u63a5\u5165\u540e\u63d0\u4f9b\u3002",
    ],
    'referencePreview': ['Preview', 'Pratonton', '预览'],
    'referenceMessage': [
      "Message the group",
      "Tulis mesej yang sopan\u2026",
      "\u8bf7\u53cb\u5584\u7559\u8a00\u2026",
    ],
    'accountSection': ['Account', 'Akaun', '账户'],
    'supportSection': ['Support', 'Bantuan', '帮助与支持'],
    'personalDetails': ['Personal details', 'Maklumat peribadi', '个人信息'],
    'saveChanges': ['Save changes', 'Simpan perubahan', '保存更改'],
    'discardTitle': ['Discard your changes?', 'Buang perubahan anda?', '放弃更改？'],
    'discardBody': [
      'Your profile edits have not been saved.',
      'Suntingan profil anda belum disimpan.',
      '您的个人资料更改尚未保存。',
    ],
    'keepEditing': ['Keep editing', 'Teruskan menyunting', '继续编辑'],
    'discardChanges': ['Discard', 'Buang', '放弃'],
    'studentsTab': ['Students', 'Pelajar', '学生'],
    'adminsTab': ['With admins', 'Dengan pentadbir', '与管理员'],
    'clearSearch': ['Clear search', 'Kosongkan carian', '清除搜索'],
    'activeFilters': ['active filters', 'penapis aktif', '项筛选已启用'],
    'studentGroup': ['Student group', 'Kumpulan pelajar', '学生群聊'],
    'adminGroup': ['Admin group', 'Kumpulan pentadbir', '管理员群聊'],
    'studentsAudience': [
      'Shared with students',
      'Dikongsi dengan pelajar',
      '学生 · 群聊',
    ],
    'studentsAdminsAudience': [
      'Group shared with students and admins',
      'Kumpulan dikongsi dengan pelajar dan pentadbir',
      '学生与管理员 · 群聊',
    ],
    'signIn': ['Sign in', 'Log masuk', '登录'],
    'signInTitle': [
      'Welcome to CampusSafe',
      'Selamat datang ke CampusSafe',
      '欢迎使用 CampusSafe',
    ],
    'signInSubtitle': [
      'Access your campus safety account.',
      'Akses akaun keselamatan kampus anda.',
      '访问您的校园安全账户。',
    ],
    'loginIdentifier': [
      'Email or student ID',
      'E-mel atau ID pelajar',
      '邮箱或学号',
    ],
    'identifierRequired': [
      'Enter your email or student ID.',
      'Masukkan e-mel atau ID pelajar.',
      '请输入邮箱或学号。',
    ],
    'password': ['Password', 'Kata laluan', '密码'],
    'passwordRequired': [
      'Enter your password.',
      'Masukkan kata laluan anda.',
      '请输入密码。',
    ],
    'showPassword': ['Show password', 'Tunjukkan kata laluan', '显示密码'],
    'hidePassword': ['Hide password', 'Sembunyikan kata laluan', '隐藏密码'],
    'signingIn': ['Signing in…', 'Sedang log masuk…', '正在登录…'],
    'authNotConnected': [
      'Sign-in is not connected yet. Use the dashboard preview to explore the UI.',
      'Log masuk belum disambungkan. Gunakan pratonton papan pemuka untuk melihat antara muka.',
      '登录服务尚未连接。您可以使用仪表盘预览查看界面。',
    ],
    'signInFailed': [
      'Could not sign in. Check your details and try again.',
      'Tidak dapat log masuk. Semak maklumat dan cuba lagi.',
      '登录失败，请检查信息后重试。',
    ],
    'previewDashboard': [
      'Preview student dashboard',
      'Pratonton papan pemuka pelajar',
      '预览学生仪表盘',
    ],
    'previewDescription': [
      'UI preview with sample data. No account sign-in is performed.',
      'Pratonton antara muka dengan data contoh. Tiada log masuk akaun dilakukan.',
      '使用示例数据预览界面，不会执行账户登录。',
    ],
    'editProfile': ['Edit profile', 'Sunting profil', '编辑个人资料'],
    'profileSubtitle': [
      'Manage your name and contact details',
      'Urus nama dan maklumat hubungan anda',
      '管理显示名称和联系信息',
    ],
    'accountDetails': ['Account details', 'Maklumat akaun', '账户信息'],
    'studentId': ['Student ID', 'ID pelajar', '学号'],
    'email': ['Email', 'E-mel', '邮箱'],
    'notProvided': ['Not provided', 'Belum diberikan', '未提供'],
    'identityManaged': [
      'Student ID and email are managed by your campus account service.',
      'ID pelajar dan e-mel diurus oleh perkhidmatan akaun kampus.',
      '学号和邮箱由校园账户服务管理。',
    ],
    'phoneOptional': [
      'Phone number (optional)',
      'Nombor telefon (pilihan)',
      '电话号码（可选）',
    ],
    'phoneInvalid': [
      'Enter a valid phone number, or leave it blank.',
      'Masukkan nombor telefon yang sah atau biarkan kosong.',
      '请输入有效的电话号码，或留空。',
    ],
    'programmeOptional': [
      'Programme / course (optional)',
      'Program / kursus (pilihan)',
      '专业／课程（可选）',
    ],
    'singleLineRequired': [
      'Please use a single line.',
      'Sila gunakan satu baris sahaja.',
      '请使用单行文本。',
    ],
    'saveProfile': ['Save profile', 'Simpan profil', '保存个人资料'],
    'profileUpdated': ['Profile updated', 'Profil dikemas kini', '个人资料已更新'],
    'openCampusMap': ['Open campus map', 'Buka peta kampus', '打开校园地图'],
    'campusMapFullScreen': [
      'View campus locations on a full-screen map',
      'Lihat lokasi kampus pada peta skrin penuh',
      '全屏查看校园位置',
    ],
    'profileConnectionRequired': [
      'Profile updates are not connected. Please try again later.',
      'Kemas kini profil belum disambungkan. Sila cuba lagi nanti.',
      '个人资料更新尚未连接，请稍后重试。',
    ],
    'profileDeviceSaveError': [
      'Your account name is up to date, but device details could not be saved. Please retry.',
      'Nama akaun anda terkini, tetapi butiran peranti tidak dapat disimpan. Sila cuba lagi.',
      '账户名称已是最新，但无法保存本机详细信息。请重试。',
    ],
    'profileLocalDetail': [
      "Saved on this device",
      "Disimpan pada peranti ini",
      "\u4fdd\u5b58\u5728\u6b64\u8bbe\u5907\u4e0a",
    ],
    'profileSaveError': [
      'Could not save your profile. Please try again.',
      'Tidak dapat menyimpan profil. Sila cuba lagi.',
      '无法保存个人资料，请重试。',
    ],
    'appearance': ['Appearance', 'Penampilan', '外观'],
    'blockSender': ['Block sender', 'Sekat penghantar', '屏蔽发送者'],
    'blockBody': [
      'Block this sender through your campus moderation service?',
      'Sekat penghantar ini melalui perkhidmatan moderasi kampus?',
      '通过校园内容管理服务屏蔽此发送者？',
    ],
    'blocked': ['Sender blocked', 'Penghantar disekat', '已屏蔽发送者'],
    'blockUnavailable': [
      'Blocking is not connected yet.',
      'Fungsi sekatan belum disambungkan.',
      '屏蔽功能尚未连接。',
    ],
    'offline': [
      'Offline · showing saved data',
      'Luar talian · data tersimpan dipaparkan',
      '离线 · 正在显示已保存的数据',
    ],
    'themeSystem': ['Use device setting', 'Ikut tetapan peranti', '跟随系统'],
    'themeLight': ['Light', 'Cerah', '浅色'],
    'themeDark': ['Dark', 'Gelap', '深色'],
    'preferenceError': [
      'Could not save. Please try again.',
      'Tidak dapat menyimpan. Sila cuba lagi.',
      '无法保存，请重试。',
    ],
    'reportIncident': ['Report an incident', 'Laporkan insiden', '报告事件'],
    'reportNotConnected': [
      'Incident reporting is not connected yet.',
      'Pelaporan insiden belum disambungkan.',
      '事件报告功能尚未连接。',
    ],
    'getHelp': ['Get help', 'Dapatkan bantuan', '寻求帮助'],
    'helpTitle': [
      'Emergency help',
      'Bantuan kecemasan',
      '\u7d27\u6025\u6c42\u52a9',
    ],
    "helpEmergencyTypes": [
      "Police, ambulance or fire",
      "Polis, ambulans atau bomba",
      "\u8b66\u5bdf\u3001\u6025\u6551\u6216\u6d88\u9632",
    ],
    "helpOfficeContacts": [
      "UTS office contacts",
      "Hubungi pejabat UTS",
      "UTS \u529e\u516c\u5ba4\u8054\u7cfb\u65b9\u5f0f",
    ],
    "helpSecurityOffice": [
      "Maintenance & Security",
      "Penyelenggaraan & Keselamatan",
      "\u7ef4\u62a4\u4e0e\u5b89\u5168",
    ],
    "helpSafetyOffice": [
      "Safety, Health & Environment",
      "Keselamatan, Kesihatan & Alam Sekitar",
      "\u5b89\u5168\u3001\u5065\u5eb7\u4e0e\u73af\u5883",
    ],
    "helpDangerHeading": [
      "If you are in danger",
      "Jika anda dalam bahaya",
      "\u5982\u679c\u60a8\u9047\u5230\u5371\u9669",
    ],
    "helpSafetySentence": [
      "Move to safety if possible. Call 999, give your exact location, and follow the operator\u2019s instructions.",
      "Pergi ke tempat selamat jika boleh. Hubungi 999, berikan lokasi tepat anda dan ikut arahan operator.",
      "\u5728\u53ef\u884c\u65f6\u8f6c\u79fb\u5230\u5b89\u5168\u5730\u70b9\u3002\u62e8\u6253 999\uff0c\u544a\u77e5\u60a8\u7684\u786e\u5207\u4f4d\u7f6e\uff0c\u5e76\u9075\u5faa\u63a5\u7ebf\u5458\u7684\u6307\u793a\u3002",
    ],
    "helpReportWhenSafe": [
      "Report in CampusSafe once you are safe.",
      "Buat laporan di CampusSafe selepas anda selamat.",
      "\u786e\u4fdd\u5b89\u5168\u540e\u518d\u4f7f\u7528 CampusSafe \u63d0\u4ea4\u62a5\u544a\u3002",
    ],
    'helpBody': [
      'In immediate danger, move to a safer place if you can and contact local emergency services. CampusSafe chat and incident reports are not emergency response channels.',
      'Jika dalam bahaya segera, pergi ke tempat lebih selamat jika boleh dan hubungi perkhidmatan kecemasan tempatan. Sembang dan laporan CampusSafe bukan saluran respons kecemasan.',
      '如面临紧急危险，请在条件允许时转移到安全地点，并联系当地紧急服务。CampusSafe 聊天和事件报告不是紧急响应渠道。',
    ],
    'contactsUnavailable': [
      'Verified campus contact details have not been supplied yet.',
      'Maklumat hubungan kampus yang disahkan belum diberikan.',
      '尚未提供经确认的校园联系方式。',
    ],
    'latestReport': [
      'Latest report update',
      'Kemas kini laporan terkini',
      '最新报告动态',
    ],
    'searchReports': [
      'Search title or report ID',
      'Cari tajuk atau ID laporan',
      '搜索标题或报告编号',
    ],
    'matchingReports': ['Matching reports', 'Laporan sepadan', '匹配报告'],
    'refreshFailed': [
      'Could not refresh. Showing previous data.',
      'Tidak dapat memuat semula. Data sebelumnya dipaparkan.',
      '刷新失败，正在显示之前的数据。',
    ],
    'lastUpdated': ['Last updated', 'Terakhir dikemas kini', '上次更新'],
    'today': ['Today', 'Hari ini', '今天'],
    'yesterday': ['Yesterday', 'Semalam', '昨天'],
    'newMessages': ['New messages', 'Mesej baharu', '新消息'],
    'sending': ['Sending…', 'Sedang menghantar…', '正在发送…'],
    'pointsGuide': ['How points work', 'Cara mata diberikan', '积分规则'],
    'pointsGuideBody': [
      'Recognise verified, constructive contributions, such as useful safety feedback and confirmed improvements. Report volume alone earns no points. Duplicate, false, or excessive reports must not be rewarded. Final points and rankings are supplied by the campus scoring service.',
      'Hargai sumbangan membina yang disahkan seperti maklum balas keselamatan berguna dan penambahbaikan yang disahkan. Jumlah laporan sahaja tidak mendapat mata. Laporan pendua, palsu atau berlebihan tidak diberi ganjaran. Mata dan kedudukan akhir dibekalkan oleh perkhidmatan pemarkahan kampus.',
      '认可经核实的建设性贡献，例如有用的安全反馈和已确认的改善。报告数量本身不获得积分。重复、虚假或过量报告不应受到奖励。最终积分与排名由校园评分服务提供。',
    ],
    'privacy': ['Privacy and safety', 'Privasi dan keselamatan', '隐私与安全'],
    'privacyBody': [
      'Use a privacy-safe display name in public spaces. Keep names, contact details, exact routines and sensitive incident information out of community chat. Your reports should only be available to you and authorised campus staff.',
      'Gunakan nama paparan yang menjaga privasi di ruang awam. Jangan kongsi nama, maklumat hubungan, rutin tepat dan butiran insiden sensitif dalam sembang komuniti. Laporan anda hanya patut tersedia kepada anda dan kakitangan kampus yang dibenarkan.',
      '在公共空间使用保护隐私的显示名称。不要在社区聊天中分享姓名、联系方式、具体行程或敏感事件信息。您的报告应仅对您和获授权的校园工作人员可见。',
    ],
    'home': ['Home', 'Utama', '首页'],
    'reports': ['My Reports', 'Laporan Saya', '我的报告'],
    'chat': ['Chat', 'Sembang', '聊天'],
    'ranking': ['Ranking', 'Kedudukan', '排名'],
    'language': ['Language settings', 'Tetapan bahasa', '语言设置'],
    'settings': ['Settings', 'Tetapan', '设置'],
    'userName': ['Display name', 'Nama paparan', '姓名'],
    'editName': ['Edit name', 'Sunting nama', '修改姓名'],
    'save': ['Save', 'Simpan', '保存'],
    'nameRequired': [
      'Please enter your name.',
      'Sila masukkan nama anda.',
      '请输入姓名。',
    ],
    'nameInvalid': [
      'Use 1–60 characters on one line.',
      'Gunakan 1–60 aksara dalam satu baris.',
      '请使用 1–60 个字符，且不要换行。',
    ],
    'nameUpdated': ['Name updated', 'Nama dikemas kini', '姓名已更新'],
    'nameSaveError': [
      'Could not save your name. Please try again.',
      'Tidak dapat menyimpan nama. Sila cuba lagi.',
      '无法保存姓名，请重试。',
    ],
    'welcome': ['Welcome,', 'Selamat datang,', '欢迎，'],
    'signingOut': ['Signing out…', 'Sedang log keluar…', '正在退出…'],
    'topContributors': ['Top contributors', 'Penyumbang teratas', '优秀贡献者'],
    'leaderboard': ['Leaderboard', 'Papan kedudukan', '贡献排行榜'],
    'signOut': ['Sign out', 'Log keluar', '退出登录'],
    'signOutTitle': [
      'Sign out of CampusSafe?',
      'Log keluar daripada CampusSafe?',
      '退出 CampusSafe？',
    ],
    'signOutBody': [
      'Your account session is managed by your campus authentication service.',
      'Sesi akaun anda diurus oleh perkhidmatan pengesahan kampus.',
      '您的账户会话由校园身份验证服务管理。',
    ],
    'signOutUnavailable': [
      'Sign-out integration is not connected in this prototype.',
      'Log keluar belum disambungkan dalam prototaip ini.',
      '此原型尚未连接退出登录功能。',
    ],
    'signOutError': [
      'Could not sign out. Please try again.',
      'Tidak dapat log keluar. Sila cuba lagi.',
      '无法退出登录，请重试。',
    ],
    'cancel': ['Cancel', 'Batal', '取消'],
    'close': ['Close', 'Tutup', '关闭'],
    'retry': ['Retry', 'Cuba lagi', '重试'],
    'studentSpace': ['YOUR CAMPUS, TOGETHER', 'KAMPUS KITA, BERSAMA', '共建安全校园'],
    'dashboardTitle': [
      'A safer campus starts with us.',
      'Kampus lebih selamat bermula dengan kita.',
      '安全校园，从我们做起。',
    ],
    'dashboardSubtitle': [
      'Stay informed. Support your community.',
      'Kekal peka. Sokong komuniti anda.',
      '关注校园，守护社区。',
    ],
    'map': ['Campus Map', 'Peta Kampus', '校园地图'],
    'mapPlaceholder': [
      'Your campus at a glance',
      'Kampus anda sepintas lalu',
      '校园概览',
    ],
    'mapDescription': [
      'Interactive map coming with campus integration.',
      'Peta interaktif akan tersedia selepas integrasi kampus.',
      '交互地图将在校园服务接入后提供。',
    ],
    'quickAccess': ['Your student space', 'Ruang pelajar anda', '学生空间'],
    'viewReports': ['Track your reports', 'Jejak laporan anda', '跟踪您的报告'],
    'joinChat': ['Connect with students', 'Berhubung dengan pelajar', '与同学交流'],
    'viewRanking': [
      'Recognize positive impact',
      'Hargai sumbangan positif',
      '认可积极贡献',
    ],
    'demo': [
      'Student UI prototype · fictional data',
      'Prototaip UI pelajar · data rekaan',
      '学生界面原型 · 虚构数据',
    ],
    'reportsTitle': [
      'Track your reports',
      'Suara anda. Kemajuan nyata.',
      '您的反馈，进展可见。',
    ],
    'reportsSubtitle': [
      'Follow your reports and understand their progress.',
      'Ikuti laporan anda dan fahami kemajuannya.',
      '查看您的报告并了解处理进度。',
    ],
    "reportsCompactSummary": [
      "{count} submitted \u00b7 {rate} resolved",
      "{count} dihantar \u00b7 {rate} selesai",
      "\u5df2\u63d0\u4ea4 {count} \u00b7 \u5df2\u89e3\u51b3 {rate}",
    ],
    "reportsYourReports": [
      "Your reports",
      "Laporan anda",
      "\u60a8\u7684\u62a5\u544a",
    ],
    "reportsAllDates": [
      "All dates",
      "Semua tarikh",
      "\u6240\u6709\u65e5\u671f",
    ],
    "reportsAllCategories": [
      "All categories",
      "Semua kategori",
      "\u6240\u6709\u7c7b\u522b",
    ],
    "reportsNotSubmitted": [
      "Not submitted",
      "Belum dihantar",
      "\u672a\u63d0\u4ea4",
    ],
    "reportsStatusHeading": [
      "Report status",
      "Status laporan",
      "\u62a5\u544a\u72b6\u6001",
    ],
    "reportsResolvedCount": [
      "{resolved} of {count} submitted reports",
      "{resolved} daripada {count} laporan dihantar",
      "{count} \u4efd\u5df2\u63d0\u4ea4\u62a5\u544a\u4e2d\uff0c{resolved} \u4efd\u5df2\u89e3\u51b3",
    ],
    "reportsShortFormula": [
      "Resolved \u00f7 submitted \u00d7 100",
      "Selesai \u00f7 dihantar \u00d7 100",
      "\u5df2\u89e3\u51b3 \u00f7 \u5df2\u63d0\u4ea4 \u00d7 100",
    ],
    "reportsByCategory": [
      "Reports by category",
      "Laporan mengikut kategori",
      "\u6309\u7c7b\u522b\u7edf\u8ba1",
    ],
    "reportsViewHistory": [
      "View report history",
      "Lihat sejarah laporan",
      "\u67e5\u770b\u62a5\u544a\u5386\u53f2",
    ],
    "reportsLatestUpdate": [
      "Latest update",
      "Kemas kini terkini",
      "\u6700\u65b0\u66f4\u65b0",
    ],
    'reportsNoCategoryData': [
      'No category data',
      'Tiada data kategori',
      '\u6682\u65e0\u7c7b\u522b\u6570\u636e',
    ],
    'reportsSearchHint': [
      'Search reports',
      'Cari laporan',
      '\u641c\u7d22\u62a5\u544a',
    ],
    'overview': ['Overview', 'Ringkasan', '概览'],
    'history': ['History', 'Sejarah', '历史'],
    'total': ['Submitted', 'Dihantar', '已提交'],
    'pending': ['Pending', 'Menunggu', '待处理'],
    'inProgress': ['In Progress', 'Dalam Proses', '处理中'],
    'resolved': ['Resolved', 'Diselesaikan', '已解决'],
    'rejected': ['Rejected', 'Ditolak', '已拒绝'],
    'failed': ['Failed to Submit', 'Gagal Dihantar', '提交失败'],
    'draft': ['Draft', 'Draf', '草稿'],
    'resolution': ["Resolution", "Penyelesaian", "\u89e3\u51b3\u7387"],
    'resolutionFormula': [
      'Resolved ÷ successfully submitted × 100. Rejected reports are included; drafts and technical failures are excluded.',
      'Diselesaikan ÷ berjaya dihantar × 100. Laporan ditolak dikira; draf dan kegagalan teknikal dikecualikan.',
      '已解决 ÷ 成功提交 × 100。包含已拒绝报告，不包含草稿和技术性提交失败。',
    ],
    'ofSubmitted': [
      'resolved / successfully submitted',
      'diselesaikan / berjaya dihantar',
      '已解决 / 成功提交',
    ],
    'filtered': [
      'Summary follows the filters below.',
      'Ringkasan mengikut penapis di bawah.',
      '概览使用下方筛选条件。',
    ],
    'statusBreakdown': ['Report progress', 'Kemajuan laporan', '报告进度'],
    'filters': ['Filters', 'Penapis', '筛选'],
    'status': ['Status', 'Status', '状态'],
    'category': ['Category', 'Kategori', '类别'],
    'all': ['All', 'Semua', '全部'],
    'sort': ['Sort', 'Susun', '排序'],
    'newest': ['Newest first', 'Terbaharu dahulu', '最新优先'],
    'oldest': ['Oldest first', 'Terlama dahulu', '最早优先'],
    'dateRange': ['Date range', 'Julat tarikh', '日期范围'],
    'clearFilters': ['Clear filters', 'Kosongkan penapis', '清除筛选'],
    'lighting': ['Lighting', 'Pencahayaan', '照明'],
    'facilities': ['Facilities', 'Kemudahan', '设施'],
    'access': ['Accessibility', 'Kebolehcapaian', '无障碍设施'],
    'environment': ['Environment', 'Persekitaran', '环境'],
    'attachment': ['Attachment recorded', 'Lampiran direkodkan', '有附件记录'],
    'noAttachment': ['No attachments', 'Tiada lampiran', '无附件'],
    'attachmentDemo': [
      'Demo attachment indicator only. No image is stored or downloaded.',
      'Penunjuk lampiran demo sahaja. Tiada imej disimpan atau dimuat turun.',
      '仅为演示附件标识，未存储或下载图片。',
    ],
    'latestUpdate': ['Latest update', 'Kemas kini terkini', '最新进展'],
    'submittedAt': ['Submitted', 'Dihantar', '提交时间'],
    'reportDetails': ['Report details', 'Butiran laporan', '报告详情'],
    'description': ['Description', 'Penerangan', '描述'],
    'location': ['Location', 'Lokasi', '地点'],
    'timeline': ['Status timeline', 'Garis masa status', '状态时间线'],
    'noReports': [
      'No reports to show',
      'Tiada laporan untuk dipaparkan',
      '暂无报告',
    ],
    'noReportsBody': [
      'Try changing your filters. Only reports belonging to the current student are displayed.',
      'Cuba ubah penapis. Hanya laporan milik pelajar semasa dipaparkan.',
      '请尝试调整筛选条件。此处仅显示当前学生的报告。',
    ],
    'noSubmitted': [
      'No successfully submitted reports',
      'Tiada laporan berjaya dihantar',
      '暂无成功提交的报告',
    ],
    'loadReports': [
      'Loading your reports',
      'Memuatkan laporan anda',
      '正在加载您的报告',
    ],
    'loadError': [
      'Unable to load this information',
      'Tidak dapat memuatkan maklumat ini',
      '无法加载此信息',
    ],
    'tryAgain': [
      'Please try again when the service is available.',
      'Sila cuba lagi apabila perkhidmatan tersedia.',
      '服务可用时请重试。',
    ],
    'technicalNotice': [
      'Submission attempts are separate from incident processing. A failed attempt is not a submitted report.',
      'Percubaan penghantaran berasingan daripada pemprosesan insiden. Percubaan gagal bukan laporan dihantar.',
      '提交尝试与事件处理分开记录，失败尝试不属于已提交报告。',
    ],
    'community': ['COMMUNITY', 'KOMUNITI', '社区'],
    'chatTitle': ['Campus safety circle', 'Ruang keselamatan kampus', '校园安全交流'],
    'chatSubtitle': [
      'A considerate space for a safer campus.',
      'Ruang saling menghormati untuk kampus lebih selamat.',
      '友善交流，共建安全校园。',
    ],
    'guidelines': ['Community guidelines', 'Panduan komuniti', '社区准则'],
    'ruleRespect': [
      'Be respectful. No harassment, threats, or spam.',
      'Hormati orang lain. Tiada gangguan, ancaman atau spam.',
      '尊重他人，禁止骚扰、威胁或刷屏。',
    ],
    'rulePrivacy': [
      'Never share student IDs, phone numbers, or private personal information.',
      'Jangan kongsi ID pelajar, nombor telefon atau maklumat peribadi.',
      '切勿分享学号、电话号码或私人信息。',
    ],
    'ruleIncidents': [
      'Do not post sensitive incident details or identify affected people without permission.',
      'Jangan siarkan butiran insiden sensitif atau identiti individu tanpa izin.',
      '未经允许，不得发布敏感事件详情或当事人身份。',
    ],
    'ruleEmergency': [
      'This chat is not monitored as an emergency channel. Use your campus emergency procedures for urgent help.',
      'Sembang ini bukan saluran kecemasan yang dipantau. Ikuti prosedur kecemasan kampus untuk bantuan segera.',
      '此聊天并非受监控的紧急求助渠道。紧急情况请遵循校园应急流程。',
    ],
    'chatDemo': [
      'Local demo only. Messages stay in memory, are not delivered to other students, and disappear when the app restarts.',
      'Demo setempat sahaja. Mesej dalam memori, tidak dihantar kepada pelajar lain dan hilang apabila aplikasi dimulakan semula.',
      '仅限本地演示。消息保存在内存中，不会发送给其他学生，重启应用后消失。',
    ],
    'messageHint': [
      'Write a respectful message…',
      'Tulis mesej yang sopan…',
      '请友善留言…',
    ],
    'send': ['Send message', 'Hantar mesej', '发送消息'],
    'you': ['You', 'Anda', '您'],
    'localOnly': ['Local demo', 'Demo setempat', '本地演示'],
    'reportMessage': ['Report message', 'Laporkan mesej', '举报消息'],
    'reportMessageTitle': [
      'Report this message?',
      'Laporkan mesej ini?',
      '举报此消息？',
    ],
    'reportMessageBody': [
      'A connected moderation service can review this message. Do not include additional private details.',
      'Perkhidmatan moderasi yang disambungkan boleh menyemak mesej ini. Jangan sertakan butiran peribadi tambahan.',
      '接入审核服务后可审查此消息。请勿附加私人信息。',
    ],
    'reportUnavailable': [
      'Demo only: no moderation service is connected. No report was sent.',
      'Demo sahaja: tiada perkhidmatan moderasi disambungkan. Tiada laporan dihantar.',
      '仅为演示：尚未接入审核服务，未发送举报。',
    ],
    'reportReceived': [
      'Message report submitted to the connected service.',
      'Laporan mesej dihantar ke perkhidmatan yang disambungkan.',
      '消息举报已提交至所连接的服务。',
    ],
    'messageFailed': [
      'Message could not be sent. Your text has been kept.',
      'Mesej tidak dapat dihantar. Teks anda dikekalkan.',
      '消息发送失败，已保留您的文字。',
    ],
    'noMessages': [
      'Start a thoughtful conversation',
      'Mulakan perbualan yang bermanfaat',
      '开启友善交流',
    ],
    'noMessagesBody': [
      'Share a constructive campus safety tip without personal details.',
      'Kongsi tip keselamatan kampus tanpa butiran peribadi.',
      '分享有益的校园安全建议，请勿包含私人信息。',
    ],
    'loadingMessages': [
      'Loading conversation',
      'Memuatkan perbualan',
      '正在加载对话',
    ],
    'positiveImpact': [
      'POSITIVE CAMPUS IMPACT',
      'IMPAK POSITIF KAMPUS',
      '校园积极贡献',
    ],
    'rankingTitle': [
      'Small actions. Shared safety.',
      'Tindakan kecil. Keselamatan bersama.',
      '点滴行动，共享安全。',
    ],
    'rankingSubtitle': [
      'Recognizing verified, constructive contributions.',
      'Menghargai sumbangan membina yang disahkan.',
      '认可经过核实的建设性贡献。',
    ],
    'rankingDemo': [
      'Fictional rankings. Points represent verified constructive contributions, never report volume. No points are awarded by this app.',
      'Kedudukan rekaan. Mata mewakili sumbangan membina yang disahkan, bukan jumlah laporan. Aplikasi ini tidak memberi mata.',
      '虚构排名。积分代表经核实的建设性贡献，与报告数量无关。本应用不会自动奖励积分。',
    ],
    'monthly': ['Monthly', 'Bulanan', '本月'],
    'allTime': ['All time', 'Sepanjang masa', '全部时间'],
    'points': ['points', 'mata', '积分'],
    'contributions': ['verified contributions', 'sumbangan disahkan', '已核实贡献'],
    'yourPosition': ['Your position', 'Kedudukan anda', '您的排名'],
    'communityRanking': ['Community ranking', 'Kedudukan komuniti', '社区排名'],
    'notRanked': [
      'Not ranked in this period',
      'Belum disenaraikan dalam tempoh ini',
      '本期暂无排名',
    ],
    'noRanking': ['No rankings yet', 'Belum ada kedudukan', '暂无排名'],
    'noRankingBody': [
      "Verified contributions will appear here.",
      "Sumbangan yang disahkan akan dipaparkan di sini.",
      "\u7ecf\u8fc7\u6838\u5b9e\u7684\u8d21\u732e\u5c06\u663e\u793a\u5728\u6b64\u5904\u3002",
    ],
    'loadingRanking': ['Loading rankings', 'Memuatkan kedudukan', '正在加载排名'],
    'preferences': ['YOUR PREFERENCES', 'PILIHAN ANDA', '您的偏好'],
    'languageTitle': [
      'Feel at home.',
      'Rasa seperti di rumah.',
      '熟悉的语言，亲切的体验。',
    ],
    'languageSubtitle': [
      'Choose the language for your student space.',
      'Pilih bahasa untuk ruang pelajar anda.',
      '选择学生空间的显示语言。',
    ],
    'currentLanguage': ['Current language', 'Bahasa semasa', '当前语言'],
    'selected': ['Selected', 'Dipilih', '已选择'],
    'sessionLanguage': [
      'Applies to these five student pages for this session. Restarting returns to English. Other team modules and user-written content are not translated.',
      'Digunakan pada lima halaman pelajar untuk sesi ini. Mula semula kembali ke bahasa Inggeris. Modul lain dan kandungan pengguna tidak diterjemahkan.',
      '仅适用于本次会话的五个学生页面，重启后恢复英语。其他团队模块和用户内容不会翻译。',
    ],
    'savedLanguage': [
      'Preference is saved by the connected host. User-written content is not translated.',
      'Pilihan disimpan oleh aplikasi hos. Kandungan pengguna tidak diterjemahkan.',
      '偏好由所连接的主应用保存，用户内容不会翻译。',
    ],
    'languageChanged': ['Language updated', 'Bahasa dikemas kini', '语言已更新'],
    'languageError': [
      'Could not save language. Your previous selection is unchanged.',
      'Tidak dapat menyimpan bahasa. Pilihan sebelumnya dikekalkan.',
      '无法保存语言，已保留之前的选择。',
    ],
    'saving': ['Saving…', 'Menyimpan…', '正在保存…'],
    'popupNewMessage': ['New chat message', 'Mesej sembang baharu', '新聊天消息'],
    'popupCommunityChat': [
      'Campus Safety Circle',
      'Komuniti Keselamatan Kampus',
      '校园安全群聊',
    ],
    'popupFacilitiesChat': [
      'Facilities Support',
      'Sokongan Kemudahan',
      '设施支持',
    ],
    'popupCleanerChat': ['Cleaner Support', 'Sokongan Kebersihan', '清洁支持'],
    'popupParkingChat': ['Parking Support', 'Sokongan Parkir', '停车支持'],
    'popupSecurityChat': [
      'Security Support',
      'Sokongan Keselamatan',
      '安保支持',
    ],
    'dismissNotification': ['Dismiss notification', 'Tutup pemberitahuan', '关闭通知'],
  };
}

class _CampusStringsDelegate extends LocalizationsDelegate<CampusStrings> {
  const _CampusStringsDelegate();
  @override
  bool isSupported(Locale locale) => LocaleController.supportedLocales.any(
    (item) => item.languageCode == locale.languageCode,
  );
  @override
  Future<CampusStrings> load(Locale locale) =>
      SynchronousFuture(CampusStrings(locale));
  @override
  bool shouldReload(_CampusStringsDelegate old) => false;
}
