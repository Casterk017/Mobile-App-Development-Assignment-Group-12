import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/campus_map_repository.dart';

import 'dart:async';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/data/student_leaderboard_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/data/student_report_submission_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_draft.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_offline.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide DatabaseException;

class _FakeAuthService extends AuthService {
  ProfileModel? nextProfile;
  Object? nextError;

  @override
  Future<ProfileModel?> getCurrentProfile() async {
    if (nextError != null) throw nextError!;
    return nextProfile;
  }
}

class _FakeLeaderboardService extends LeaderboardService {
  @override
  Future<List<LeaderboardRecord>> getStudentLeaderboard(
    DbRankingPeriod period, {
    int limit = 20,
  }) async {
    if (nextError != null) throw nextError!;
    return const [];
  }

  LeaderboardRecord? monthly;
  LeaderboardRecord? allTime;
  Object? nextError;

  @override
  Future<LeaderboardRecord?> getMyStudentRank(DbRankingPeriod period) async {
    if (nextError != null) throw nextError!;
    return period == DbRankingPeriod.monthly ? monthly : allTime;
  }
}

class _FakePinService extends PinService {
  @override
  Future<List<PinReportSummaryRecord>> getPinReportSummaries({
    String? pinId,
  }) async {
    if (nextError != null) throw nextError!;
    return const [];
  }

  List<PresetPinRecord> pins = const [];
  CampusBoundsModel? bounds;
  Object? nextError;

  @override
  Future<List<PresetPinRecord>> getPresetPins() async {
    if (nextError != null) throw nextError!;
    return pins;
  }

  @override
  Future<CampusBoundsModel> getCampusBounds() async {
    if (nextError != null) throw nextError!;
    return bounds!;
  }
}

class _FakeCategoryService extends CategoryService {
  List<CategoryMappingModel> categories = const [];
  Object? nextError;

  @override
  Future<List<CategoryMappingModel>> getActiveReportCategories() async {
    if (nextError != null) throw nextError!;
    return categories;
  }
}

class _FakeChatService extends ChatService {
  @override
  Future<ChatChannelModel> getCommunityChannel() async {
    if (nextError != null) throw nextError!;
    return ChatChannelModel(
      id: 'room',
      type: ChatChannelType.community,
      createdAt: DateTime.utc(2026),
    );
  }

  List<ChatMessageRecord> messages = const [];
  Object? nextError;

  @override
  Future<List<ChatMessageRecord>> getMessages(
    String channelId, {
    int limit = 100,
    DateTime? beforeSentAt,
    String? beforeId,
  }) async {
    if (nextError != null) throw nextError!;
    return messages;
  }
}

class _FakeReportService extends ReportService {
  IncidentReportModel? knownReport;
  @override
  Future<IncidentReportModel?> getReportById(String reportId) async =>
      knownReport;

  PaginatedResult<IncidentReportModel>? nextPage;
  Object? getError;

  final List<String> submittedTitles = [];
  final List<int> submittedAttachmentCounts = [];
  Future<IncidentReportModel> Function(
    String title,
    List<ReportAttachmentUpload> attachments,
  )?
  onSubmit;

  @override
  Future<PaginatedResult<IncidentReportModel>> getMyReports({
    int limit = 10,
    int offset = 0,
    DbReportStatus? status,
    String? categoryKey,
    String? search,
  }) async {
    if (getError != null) throw getError!;
    return nextPage!;
  }

  @override
  Future<IncidentReportModel> submitReport({
    String? pinId,
    required String categoryKey,
    required String title,
    required String location,
    required String description,
    double? reporterLat,
    double? reporterLng,
    List<ReportAttachmentUpload> attachments = const [],
  }) async {
    submittedTitles.add(title);
    submittedAttachmentCounts.add(attachments.length);
    if (onSubmit != null) {
      return onSubmit!(title, attachments);
    }
    final now = DateTime.utc(2026, 12, 30, 12);
    return IncidentReportModel(
      id: 'srv-${submittedTitles.length}',
      reportCode: 'UTS-${2000 + submittedTitles.length}',
      reporterId: 'user-a',
      pinId: pinId,
      categoryKey: categoryKey,
      title: title,
      location: location,
      description: description,
      status: DbReportStatus.pending,
      reporterLat: reporterLat,
      reporterLng: reporterLng,
      isGpsVerified: true,
      attachmentPaths: [
        for (var i = 0; i < attachments.length; i++) 'user-a/batch/$i.jpg',
      ],
      createdAt: now,
      submittedAt: now,
      updatedAt: now,
      updates: [
        ReportUpdateRecord(
          id: 'upd-${submittedTitles.length}',
          reportId: 'srv-${submittedTitles.length}',
          status: DbReportStatus.pending,
          note: 'Report received for review.',
          createdAt: now,
        ),
      ],
    );
  }
}

IncidentReportModel _makeReport({
  required String id,
  required String code,
  required String userId,
  required DbReportStatus status,
  required DateTime createdAt,
  String title = 'Test Incident',
  String categoryKey = 'facilities',
}) => IncidentReportModel(
  id: id,
  reportCode: code,
  reporterId: userId,
  pinId: 'pin_block_5',
  categoryKey: categoryKey,
  title: title,
  location: 'UTS Block 5',
  description: 'Details for $title',
  status: status,
  reporterLat: 2.341,
  reporterLng: 111.845,
  isGpsVerified: true,
  attachmentPaths: const ['user-a/1/photo.jpg'],
  createdAt: createdAt,
  submittedAt: createdAt,
  resolvedAt: status == DbReportStatus.resolved ? createdAt : null,
  updatedAt: createdAt,
  updates: [
    ReportUpdateRecord(
      id: 'upd-$id',
      reportId: id,
      status: status,
      note: 'Status set to ${status.value}',
      createdAt: createdAt,
    ),
  ],
);

class _FailingCache extends OfflineCacheService {
  _FailingCache(this.delegate);
  final OfflineCacheService delegate;
  bool fail = true;
  @override
  Future<void> upsertCachedReport(
    String userId,
    IncidentReportModel report, {
    DateTime? syncedAt,
  }) async {
    if (fail) throw const FileSystemException('disk unavailable');
    await delegate.upsertCachedReport(userId, report, syncedAt: syncedAt);
  }
}

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late OfflineDatabase offlineDb;
  late _FakeAuthService authService;
  late _FakeLeaderboardService leaderboardService;
  late _FakePinService pinService;
  late _FakeCategoryService categoryService;
  late _FakeChatService chatService;
  late _FakeReportService reportService;
  late OfflineCacheService cacheService;
  late PendingReportQueue queue;
  late OfflineSyncService syncService;
  var now = DateTime.utc(2026, 12, 30, 10, 0);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('campus_cache_test_');
    offlineDb = OfflineDatabase.custom(
      databaseFactory: databaseFactoryFfi,
      databasePath: '${tempDir.path}${Platform.pathSeparator}test_cache.db',
    );
    authService = _FakeAuthService();
    leaderboardService = _FakeLeaderboardService();
    pinService = _FakePinService();
    categoryService = _FakeCategoryService();
    chatService = _FakeChatService();
    reportService = _FakeReportService();
    now = DateTime.utc(2026, 12, 30, 10, 0);

    cacheService = OfflineCacheService(
      database: offlineDb,
      authService: authService,
      pinService: pinService,
      categoryService: categoryService,
      reportService: reportService,
      leaderboardService: leaderboardService,
      chatService: chatService,
      maxResolvedReports: 2,
      maxMessagesPerChannel: 5,
      clock: () => now,
    );
    queue = PendingReportQueue(
      database: offlineDb,
      cacheService: cacheService,
      storageRootProvider: () async => tempDir,
      clock: () => now,
    );
    syncService = OfflineSyncService(
      reportService: reportService,
      cacheService: cacheService,
      pendingQueue: queue,
    );
  });

  tearDown(() async {
    await offlineDb.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Stale-While-Revalidate Reference & Profile Reads', () {
    test('caches pins, bounds, categories, and profile+ranks and serves cache offline', () async {
      authService.nextProfile = ProfileModel(
        id: 'user-a',
        email: 'oak@student.uts.edu.my',
        displayName: 'Edmund',
        publicAlias: 'Quiet Oak',
        role: UserRole.user,
        createdAt: now,
        updatedAt: now,
      );
      leaderboardService.monthly = const LeaderboardRecord(
        profileId: 'user-a',
        rank: 4,
        publicAlias: 'Quiet Oak',
        points: 120,
        verifiedContributions: 6,
      );
      leaderboardService.allTime = const LeaderboardRecord(
        profileId: 'user-a',
        rank: 6,
        publicAlias: 'Quiet Oak',
        points: 590,
        verifiedContributions: 25,
      );
      pinService.bounds = CampusBoundsModel(
        minLat: 2.3400,
        maxLat: 2.3428,
        minLng: 111.8415,
        maxLng: 111.8505,
        updatedAt: now,
      );
      pinService.pins = const [
        PresetPinRecord(
          id: 'pin_block_5',
          blockName: 'UTS Block 5',
          sectionTitle: 'Academic Block',
          description: 'Labs',
          lat: 2.340639,
          lng: 111.844194,
          imageUrls: ['https://example.com/block5.jpg'],
        ),
      ];
      categoryService.categories = [
        CategoryMappingModel(
          categoryKey: 'facilities',
          displayLabel: 'Broken Facility',
          department: AdminDepartment.facilities,
          isActive: true,
          createdAt: now,
        ),
      ];

      // Online fetch populates SQLite
      final onlineProfile = await cacheService.getProfileAndRanks('user-a');
      final onlineBounds = await cacheService.getCampusBounds();
      final onlinePins = await cacheService.getPresetPins();
      final onlineCategories = await cacheService.getActiveReportCategories();

      expect(onlineProfile.isFromCache, isFalse);
      expect(onlineBounds.isFromCache, isFalse);
      expect(onlinePins.isFromCache, isFalse);
      expect(onlineCategories.isFromCache, isFalse);

      // Simulate offline network error
      const offlineError = DatabaseException(
        code: 'fetch_failed',
        message: 'SocketException: Failed host lookup',
        cause: SocketException('Failed host lookup'),
      );
      authService.nextError = offlineError;
      pinService.nextError = offlineError;
      categoryService.nextError = offlineError;

      final cachedProfile = await cacheService.getProfileAndRanks('user-a');
      final cachedBounds = await cacheService.getCampusBounds();
      final cachedPins = await cacheService.getPresetPins();
      final cachedCategories = await cacheService.getActiveReportCategories();

      expect(cachedProfile.isFromCache, isTrue);
      expect(cachedProfile.data.profile.displayName, 'Edmund');
      expect(cachedProfile.data.monthlyRank?.rank, 4);
      expect(cachedProfile.data.allTimeRank?.points, 590);
      expect(cachedBounds.isFromCache, isTrue);
      expect(cachedBounds.data.contains(2.3410, 111.8450), isTrue);
      expect(cachedPins.isFromCache, isTrue);
      expect(cachedPins.data.single.imageUrls, [
        'https://example.com/block5.jpg',
      ]);
      expect(cachedCategories.isFromCache, isTrue);
      expect(cachedCategories.data.single.categoryKey, 'facilities');
    });

    test('never masks auth/RLS DatabaseException with stale cache', () async {
      pinService.bounds = CampusBoundsModel(
        minLat: 2.34,
        maxLat: 2.3428,
        minLng: 111.8415,
        maxLng: 111.8505,
        updatedAt: now,
      );
      await cacheService.getCampusBounds();

      pinService.nextError = const DatabaseException(
        code: '42501',
        message: 'permission denied for table campus_settings',
      );

      await expectLater(
        () => cacheService.getCampusBounds(),
        throwsA(
          isA<DatabaseException>().having((e) => e.code, 'code', '42501'),
        ),
      );
    });

    test('scope guard blocks caching admin profiles and admin_super_admin channels', () async {
      authService.nextProfile = ProfileModel(
        id: 'admin-1',
        email: 'facilities.admin@uts.edu.my',
        displayName: 'Encik Hafiz',
        publicAlias: 'Facilities Admin',
        role: UserRole.admin,
        department: AdminDepartment.facilities,
        createdAt: now,
        updatedAt: now,
      );
      await cacheService.getProfileAndRanks('admin-1');
      final db = await offlineDb.open();
      final rows = await db.query('cached_profile');
      expect(rows, isEmpty);

      await expectLater(
        () => cacheService.getChannelMessages(
          userId: 'user-a',
          channelId: 'staff-chan',
          channelType: ChatChannelType.adminSuperAdmin,
        ),
        throwsA(
          isA<DatabaseException>().having(
            (e) => e.code,
            'code',
            'cache_scope_denied',
          ),
        ),
      );
    });
  });

  group('Retention Caps & Cascading Deletes', () {
    test('retains all unresolved reports while pruning old resolved reports and cascading updates', () async {
      final reports = [
        _makeReport(
          id: 'r-pending',
          code: 'UTS-1005',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: DateTime.utc(2026, 12, 1),
          title: 'Old pending issue',
        ),
        _makeReport(
          id: 'r-progress',
          code: 'UTS-1004',
          userId: 'user-a',
          status: DbReportStatus.inProgress,
          createdAt: DateTime.utc(2026, 12, 2),
          title: 'Ongoing issue',
        ),
        _makeReport(
          id: 'r-res-1',
          code: 'UTS-1001',
          userId: 'user-a',
          status: DbReportStatus.resolved,
          createdAt: DateTime.utc(2026, 12, 3),
          title: 'Resolved oldest',
        ),
        _makeReport(
          id: 'r-res-2',
          code: 'UTS-1002',
          userId: 'user-a',
          status: DbReportStatus.resolved,
          createdAt: DateTime.utc(2026, 12, 4),
          title: 'Resolved middle',
        ),
        _makeReport(
          id: 'r-res-3',
          code: 'UTS-1003',
          userId: 'user-a',
          status: DbReportStatus.rejected,
          createdAt: DateTime.utc(2026, 12, 5),
          title: 'Rejected newest',
        ),
      ];
      reportService.nextPage = PaginatedResult(
        items: reports,
        totalCount: reports.length,
        hasMore: false,
        limit: 10,
        offset: 0,
      );

      await cacheService.getMyReportsPage(userId: 'user-a');

      // Go offline and read back from SQLite (maxResolvedReports = 2)
      reportService.getError = const DatabaseException(
        code: 'network_offline',
        message: 'Offline',
      );
      final cachedPage = await cacheService.getMyReportsPage(
        userId: 'user-a',
        limit: 10,
      );

      expect(cachedPage.isFromCache, isTrue);
      final ids = cachedPage.data.items.map((r) => r.id).toSet();
      expect(ids, {'r-pending', 'r-progress', 'r-res-2', 'r-res-3'});
      expect(ids.contains('r-res-1'), isFalse);

      // Verify ON DELETE CASCADE cleaned up pruned report's timeline updates
      final db = await offlineDb.open();
      final prunedUpdates = await db.query(
        'cached_report_updates',
        where: 'report_id = ?',
        whereArgs: ['r-res-1'],
      );
      expect(prunedUpdates, isEmpty);
    });

    test(
      'caps cached_messages to latest maxMessagesPerChannel per channel',
      () async {
        chatService.messages = [
          for (var i = 1; i <= 8; i++)
            ChatMessageRecord(
              id: 'm-$i',
              channelId: 'chan-comm',
              senderId: 'user-a',
              senderAlias: 'Quiet Oak',
              senderRole: UserRole.user,
              body: 'Message $i',
              sentAt: DateTime.utc(2026, 12, 30, 9, i),
            ),
        ];

        await cacheService.getChannelMessages(
          userId: 'user-a',
          channelId: 'chan-comm',
          channelType: ChatChannelType.community,
          limit: 10,
        );

        chatService.nextError = const SocketException('No internet');
        final cached = await cacheService.getChannelMessages(
          userId: 'user-a',
          channelId: 'chan-comm',
          channelType: ChatChannelType.community,
          limit: 10,
        );

        expect(cached.isFromCache, isTrue);
        // Retained latest 5 messages (m-4..m-8), returned oldest-to-newest
        expect(cached.data.map((m) => m.id).toList(), [
          'm-4',
          'm-5',
          'm-6',
          'm-7',
          'm-8',
        ]);
      },
    );
  });

  group('Offline Outbox, Locked FIFO Flush & Privacy Wipe', () {
    test('queues offline report with app-private photo copy, captures bounds flag, and flushes FIFO once under concurrent calls', () async {
      // Seed cached campus bounds so capture-time check works offline
      pinService.bounds = CampusBoundsModel(
        minLat: 2.3400,
        maxLat: 2.3428,
        minLng: 111.8415,
        maxLng: 111.8505,
        updatedAt: now,
      );
      await cacheService.getCampusBounds();

      // Offline submit #1 (with photo, inside campus)
      reportService.onSubmit = (_, _) => throw const DatabaseException(
        code: 'network_offline',
        message: 'SocketException: Network is unreachable',
      );

      final outcome1 = await syncService.submitReportOrQueue(
        reporterId: 'user-a',
        pinId: 'pin_block_5',
        categoryKey: 'facilities',
        title: 'First offline report',
        location: 'UTS Block 5',
        description: 'Broken latch',
        reporterLat: 2.3410,
        reporterLng: 111.8450,
        attachments: [
          ReportAttachmentUpload(
            fileName: 'evidence.jpg',
            bytes: Uint8List.fromList([1, 2, 3, 4]),
          ),
        ],
      );

      expect(outcome1.isQueuedOffline, isTrue);
      final draft1 = outcome1.queuedDraft!;
      expect(draft1.wasInCampusAtCapture, isTrue);
      expect(draft1.photos.length, 1);
      final savedPhotoFile = File(draft1.photos.single.localPath);
      expect(await savedPhotoFile.exists(), isTrue);

      // Advance clock for FIFO ordering and queue #2 (outside campus)
      now = now.add(const Duration(minutes: 2));
      final outcome2 = await syncService.submitReportOrQueue(
        reporterId: 'user-a',
        pinId: 'pin_carpark',
        categoryKey: 'parking',
        title: 'Second offline report',
        location: 'Multi-Storey Carpark',
        description: 'Blocked lane',
        reporterLat: 2.3000,
        reporterLng: 111.8000,
      );
      expect(outcome2.queuedDraft!.wasInCampusAtCapture, isFalse);

      // Restore network with slight async delay to test concurrent flush lock
      reportService.submittedTitles.clear();
      reportService.submittedAttachmentCounts.clear();
      reportService.onSubmit = (title, attachments) async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        final idx = reportService.submittedTitles.length;
        return _makeReport(
          id: 'server-$idx',
          code: 'UTS-${3000 + idx}',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: now.add(Duration(seconds: idx)),
          title: title,
        );
      };

      // Trigger two concurrent flushes — lock must prevent duplicate uploads!
      final results = await Future.wait([
        syncService.flushPendingReports('user-a'),
        syncService.flushPendingReports('user-a'),
      ]);

      expect(results[0].syncedReports.length, 2);
      expect(results[1].syncedReports.length, 2);
      expect(reportService.submittedTitles, [
        'First offline report',
        'Second offline report',
      ]);
      expect(reportService.submittedAttachmentCounts, [1, 0]);
      expect(await queue.listForUser('user-a'), isEmpty);
      expect(await savedPhotoFile.exists(), isFalse);

      // Verify synced reports were upserted into cached_reports
      reportService.getError = const SocketException('Offline again');
      final cachedReports = await cacheService.getMyReportsPage(
        userId: 'user-a',
      );
      expect(cachedReports.data.items.map((r) => r.title).toSet(), {
        'First offline report',
        'Second offline report',
      });
    });

    test('clearUserData wipes user tables and queued photo files without touching other users or shared pins', () async {
      // Shared reference pin
      pinService.pins = const [
        PresetPinRecord(
          id: 'pin_block_1',
          blockName: 'UTS Block 1',
          sectionTitle: 'Academic Block',
          description: 'Classrooms',
          lat: 2.341667,
          lng: 111.844333,
          imageUrls: [],
        ),
      ];
      await cacheService.getPresetPins();

      // Queue offline photo drafts for user-a and user-b
      final draftA = await queue.enqueue(
        reporterId: 'user-a',
        categoryKey: 'facilities',
        title: 'User A draft',
        location: 'Block 1',
        description: 'Private draft A',
        attachments: [
          ReportAttachmentUpload(
            fileName: 'a.jpg',
            bytes: Uint8List.fromList([9, 8, 7]),
          ),
        ],
      );
      final draftB = await queue.enqueue(
        reporterId: 'user-b',
        categoryKey: 'security',
        title: 'User B draft',
        location: 'Main Entrance',
        description: 'Private draft B',
        attachments: [
          ReportAttachmentUpload(
            fileName: 'b.jpg',
            bytes: Uint8List.fromList([6, 5, 4]),
          ),
        ],
      );

      await cacheService.upsertCachedReport(
        'user-a',
        _makeReport(
          id: 'ra-1',
          code: 'UTS-4001',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: now,
        ),
      );

      final photoA = File(draftA.photos.single.localPath);
      final photoB = File(draftB.photos.single.localPath);
      expect(await photoA.exists(), isTrue);
      expect(await photoB.exists(), isTrue);

      // Sign-out wipe for user-a
      await cacheService.clearUserData('user-a');

      // user-a data & photo files are completely gone
      expect(await queue.listForUser('user-a'), isEmpty);
      expect(await photoA.exists(), isFalse);
      final db = await offlineDb.open();
      expect(
        await db.query(
          'cached_reports',
          where: 'user_id = ?',
          whereArgs: ['user-a'],
        ),
        isEmpty,
      );
      expect(
        await db.query(
          'cached_report_updates',
          where: 'report_id = ?',
          whereArgs: ['ra-1'],
        ),
        isEmpty,
      );

      // user-b and shared campus pins remain intact
      expect((await queue.listForUser('user-b')).length, 1);
      expect(await photoB.exists(), isTrue);
      expect((await db.query('cached_pins')).length, 1);
    });

    test('caches profile avatarUrl offline, updates local avatar path, and cleans up on sign-out', () async {
      const userId = 'student-avatar-1';
      const firstUrl =
          'https://example.supabase.co/storage/v1/object/public/profile-avatars/student-avatar-1/avatar_1.jpg';
      const secondUrl =
          'https://example.supabase.co/storage/v1/object/public/profile-avatars/student-avatar-1/avatar_2.png';

      authService.nextProfile = ProfileModel(
        id: userId,
        email: 'avatar@student.uts.edu.my',
        displayName: 'Avatar Student',
        publicAlias: 'AvatarAlias',
        role: UserRole.user,
        avatarUrl: firstUrl,
        createdAt: now,
        updatedAt: now,
      );

      final online = await cacheService.getProfileAndRanks(userId);
      expect(online.isFromCache, isFalse);
      expect(online.data.profile.avatarUrl, firstUrl);

      // Save a local avatar file copy via updateCachedProfileAvatar
      final avatarDir = Directory('${tempDir.path}/avatars/$userId');
      await avatarDir.create(recursive: true);
      final localFile1 = File('${avatarDir.path}/avatar_1.jpg')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final localFile2 = File('${avatarDir.path}/avatar_2.png')
        ..writeAsBytesSync([5, 6, 7, 8]);

      await cacheService.updateCachedProfileAvatar(
        userId: userId,
        avatarUrl: firstUrl,
        avatarLocalPath: localFile1.path,
      );

      // Offline fallback returns both avatarUrl and avatarLocalPath
      authService.nextError = const SocketException('No internet');
      final offline1 = await cacheService.getProfileAndRanks(userId);
      expect(offline1.isFromCache, isTrue);
      expect(offline1.data.profile.avatarUrl, firstUrl);
      expect(offline1.data.avatarLocalPath, localFile1.path);

      // Replacing avatar deletes the previous local file
      await cacheService.updateCachedProfileAvatar(
        userId: userId,
        avatarUrl: secondUrl,
        avatarLocalPath: localFile2.path,
      );
      expect(await localFile1.exists(), isFalse);
      expect(await localFile2.exists(), isTrue);

      final offline2 = await cacheService.getProfileAndRanks(userId);
      expect(offline2.data.profile.avatarUrl, secondUrl);
      expect(offline2.data.avatarLocalPath, localFile2.path);

      // Sign-out wipe removes cached_profile row AND deletes localFile2 on disk
      await cacheService.clearUserData(userId);
      expect(await localFile2.exists(), isFalse);
    });

    test(
      'upgrades existing v1 SQLite database to v2 with avatar columns intact',
      () async {
        final upgradeDbPath = '${tempDir.path}/legacy_v1.db';
        final legacyDb = await databaseFactoryFfi.openDatabase(
          upgradeDbPath,
          options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, version) async {
              await db.execute('''
              CREATE TABLE cached_profile (
                user_id TEXT PRIMARY KEY,
                email TEXT NOT NULL,
                display_name TEXT NOT NULL,
                public_alias TEXT NOT NULL,
                role TEXT NOT NULL CHECK (role = 'user'),
                monthly_rank INTEGER,
                monthly_points INTEGER,
                monthly_verified_contributions INTEGER,
                all_time_rank INTEGER,
                all_time_points INTEGER,
                all_time_verified_contributions INTEGER,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                synced_at TEXT NOT NULL
              )
            ''');
              await db.insert('cached_profile', {
                'user_id': 'legacy-user',
                'email': 'legacy@student.uts.edu.my',
                'display_name': 'Legacy Student',
                'public_alias': 'LegacyAlias',
                'role': 'user',
                'created_at': now.toUtc().toIso8601String(),
                'updated_at': now.toUtc().toIso8601String(),
                'synced_at': now.toUtc().toIso8601String(),
              });
            },
          ),
        );
        await legacyDb.close();

        final upgraded = OfflineDatabase.custom(
          databaseFactory: databaseFactoryFfi,
          databasePath: upgradeDbPath,
        );
        try {
          final db = await upgraded.open();
          final rows = await db.query(
            'cached_profile',
            where: 'user_id = ?',
            whereArgs: ['legacy-user'],
          );
          expect(rows, hasLength(1));
          expect(rows.first.containsKey('avatar_url'), isTrue);
          expect(rows.first.containsKey('avatar_local_path'), isTrue);
          expect(rows.first['avatar_url'], isNull);
          expect(rows.first['avatar_local_path'], isNull);
        } finally {
          await upgraded.close();
        }
      },
    );
  });
  group('Student UI guarded offline integration', () {
    test('opening the signed-in app prepares categories and pin locations before any report form', () async {
      pinService.bounds = CampusBoundsModel(
        minLat: 2.3400,
        maxLat: 2.3428,
        minLng: 111.8415,
        maxLng: 111.8505,
        updatedAt: now,
      );
      pinService.pins = const [
        PresetPinRecord(
          id: 'office',
          blockName: 'Administration Block',
          sectionTitle: 'Office',
          description: 'Main office',
          lat: 2.341,
          lng: 111.845,
          imageUrls: ['https://campus.test/office.jpg'],
        ),
      ];
      categoryService.categories = [
        CategoryMappingModel(
          categoryKey: 'facilities',
          displayLabel: 'Facilities',
          department: AdminDepartment.facilities,
          isActive: true,
          createdAt: now,
        ),
      ];
      var online = true;
      final safe = OfflineSyncService(
        reportService: reportService,
        cacheService: cacheService,
        pendingQueue: queue,
        safeMode: true,
        currentUserId: () => 'user-a',
        onlineProbe: () async => online,
      );
      final services = StudentOfflineServices(
        cache: cacheService,
        queue: queue,
        sync: safe,
        currentUserId: () => 'user-a',
      );
      final controller = StudentOutboxController(
        studentId: 'user-a',
        services: services,
        onSynced: (_) {},
        pollInterval: const Duration(hours: 1),
      );
      await controller.synchronize();
      controller.dispose();
      await offlineDb.close();
      online = false;
      pinService.nextError = const SocketException('offline');
      categoryService.nextError = const SocketException('offline');
      final repository = CampusMapRepository(
        service: pinService,
        cache: cacheService,
        currentStudentId: () => 'user-a',
      );
      final map = await repository.load();
      expect(map.offline, isTrue);
      expect(map.pins.single.blockName, 'Administration Block');
      expect(map.pins.single.imageUrls, ['https://campus.test/office.jpg']);
      final gateway = SupabaseStudentReportSubmissionGateway(
        reports: reportService,
        offlineServices: services,
        currentStudentId: () => 'user-a',
      );
      expect((await gateway.categories('user-a')).single.key, 'facilities');
      for (final source in ['Home', 'Full map']) {
        final vm = ReportSubmissionViewModel(
          studentId: 'user-a',
          gateway: gateway,
          sessionActive: () => true,
        );
        await vm.loadCategories();
        expect(vm.loadFailed, isFalse);
        final pin = map.pins.single;
        await vm.submit(
          ReportDraft(
            title: '$source offline report',
            categoryKey: 'facilities',
            pinId: pin.id,
            location: '${pin.blockName} - ${pin.sectionTitle}',
            description: 'Broken light',
          ),
        );
        expect(vm.queued, isNotNull);
        expect(vm.queued!.pinId, 'office');
        expect(vm.queued!.location, 'Administration Block - Office');
        expect(vm.queued!.reporterLat, isNull);
        vm.dispose();
      }
      expect(await queue.listForUser('user-a'), hasLength(2));
      expect(reportService.submittedTitles, isEmpty);
    });

    test(
      'background sync does not submit until the app returns to foreground',
      () async {
        var foreground = false;
        final safe = OfflineSyncService(
          reportService: reportService,
          cacheService: cacheService,
          pendingQueue: queue,
          safeMode: true,
          currentUserId: () => 'user-a',
          onlineProbe: () async => true,
          canSendNow: () => foreground,
        );
        await safe.submitReportOrQueue(
          reporterId: 'user-a',
          categoryKey: 'facilities',
          title: 'Waiting',
          location: 'Library',
          description: 'Light',
        );
        await safe.flushPendingReports('user-a');
        expect(reportService.submittedTitles, isEmpty);
        expect(await queue.listForUser('user-a'), hasLength(1));
        foreground = true;
        await safe.flushPendingReports('user-a');
        expect(reportService.submittedTitles, ['Waiting']);
        expect(await queue.listForUser('user-a'), isEmpty);
      },
    );

    test(
      'offline map keeps cached pins and does not invent report counts',
      () async {
        pinService.bounds = CampusBoundsModel(
          minLat: 2.3400,
          maxLat: 2.3428,
          minLng: 111.8415,
          maxLng: 111.8505,
          updatedAt: now,
        );
        pinService.pins = const [
          PresetPinRecord(
            id: 'library',
            blockName: 'Library',
            sectionTitle: 'Entrance',
            description: 'Library entrance',
            lat: 2.341,
            lng: 111.845,
            imageUrls: [],
          ),
        ];
        final repository = CampusMapRepository(
          service: pinService,
          currentStudentId: () => 'user-a',
          cache: cacheService,
        );
        expect((await repository.load()).reportsAvailable, isTrue);
        pinService.nextError = const SocketException('offline');
        final saved = await repository.load();
        expect(saved.offline, isTrue);
        expect(saved.pins.single.id, 'library');
        expect(saved.reports, isEmpty);
        expect(saved.reportsAvailable, isFalse);
        expect(saved.syncedAt, isNotNull);
      },
    );

    test('confirmed profile edits retain cached rank and clean replaced avatar files', () async {
      ProfileModel profile(String name, String url) => ProfileModel(
        id: 'user-a',
        email: 'a@student.uts.edu.my',
        displayName: name,
        publicAlias: 'Alias',
        role: UserRole.user,
        avatarUrl: url,
        createdAt: now,
        updatedAt: now,
      );
      authService.nextProfile = profile('Before', 'https://example.com/a.jpg');
      leaderboardService.monthly = const LeaderboardRecord(
        profileId: 'user-a',
        rank: 2,
        publicAlias: 'Alias',
        points: 40,
        verifiedContributions: 2,
      );
      await cacheService.getProfileAndRanks('user-a');
      final photo = File('${tempDir.path}/old-profile.image');
      await photo.writeAsBytes([1, 2, 3]);
      await cacheService.updateCachedProfileAvatar(
        userId: 'user-a',
        avatarUrl: authService.nextProfile!.avatarUrl,
        avatarLocalPath: photo.path,
      );
      await cacheService.updateCachedStudentProfile(
        profile('After', 'https://example.com/a.jpg'),
      );
      authService.nextError = const SocketException('offline');
      var saved = (await cacheService.getProfileAndRanks('user-a')).data;
      expect(saved.profile.displayName, 'After');
      expect(saved.monthlyRank!.rank, 2);
      expect(saved.avatarLocalPath, photo.path);
      await cacheService.updateCachedStudentProfile(
        profile('After', 'https://example.com/b.jpg'),
      );
      saved = (await cacheService.getProfileAndRanks('user-a')).data;
      expect(saved.avatarLocalPath, isNull);
      expect(saved.monthlyRank!.points, 40);
      expect(await photo.exists(), isFalse);
    });

    test(
      'offline report and photo copies survive reopening, then upload once',
      () async {
        var online = false;
        final safe = OfflineSyncService(
          reportService: reportService,
          cacheService: cacheService,
          pendingQueue: queue,
          safeMode: true,
          currentUserId: () => 'user-a',
          onlineProbe: () async => online,
        );
        final outcome = await safe.submitReportOrQueue(
          reporterId: 'user-a',
          pinId: 'pin_block_5',
          categoryKey: 'facilities',
          title: 'Offline light',
          location: 'Library',
          description: 'Broken light',
          attachments: [
            ReportAttachmentUpload(
              fileName: 'lamp.png',
              bytes: Uint8List.fromList([1, 2, 3]),
              contentType: 'image/png',
            ),
          ],
        );
        expect(outcome.isQueuedOffline, isTrue);
        expect(reportService.submittedTitles, isEmpty);
        final path = outcome.queuedDraft!.photos.single.localPath;
        await offlineDb.close();
        final restored = await queue.listForUser('user-a');
        expect(restored.single.title, 'Offline light');
        expect(await File(path).readAsBytes(), [1, 2, 3]);
        online = true;
        final result = await safe.flushPendingReports('user-a');
        expect(result.syncedReports.single.title, 'Offline light');
        expect(result.syncedByLocalId.keys, contains(restored.single.localId));
        await safe.flushPendingReports('user-a');
        expect(reportService.submittedTitles, ['Offline light']);
        expect(await queue.listForUser('user-a'), isEmpty);
        expect(await File(path).exists(), isFalse);
      },
    );

    test(
      'lost response is held for review and automatic sync never resends it',
      () async {
        reportService.onSubmit = (_, _) async =>
            throw const SocketException('response lost');
        final safe = OfflineSyncService(
          reportService: reportService,
          cacheService: cacheService,
          pendingQueue: queue,
          safeMode: true,
          currentUserId: () => 'user-a',
          onlineProbe: () async => true,
        );
        final outcome = await safe.submitReportOrQueue(
          reporterId: 'user-a',
          categoryKey: 'facilities',
          title: 'Uncertain',
          location: 'Library',
          description: 'Broken',
        );
        expect(outcome.queuedDraft!.needsSubmissionCheck, isTrue);
        await safe.flushPendingReports('user-a');
        await safe.flushPendingReports('user-a');
        expect(reportService.submittedTitles, ['Uncertain']);
        await queue.retryAfterReview(outcome.queuedDraft!.localId, 'user-a');
        reportService.onSubmit = null;
        await safe.flushPendingReports('user-a');
        expect(reportService.submittedTitles, ['Uncertain', 'Uncertain']);
      },
    );

    test(
      'interrupted in-flight upload is never automatically retried on restart',
      () async {
        final draft = await queue.enqueue(
          reporterId: 'user-a',
          categoryKey: 'facilities',
          title: 'Interrupted',
          location: 'Library',
          description: 'Broken',
        );
        await queue.markSyncing(draft.localId);
        final safe = OfflineSyncService(
          reportService: reportService,
          cacheService: cacheService,
          pendingQueue: queue,
          safeMode: true,
          currentUserId: () => 'user-a',
          onlineProbe: () async => true,
        );
        await safe.flushPendingReports('user-a');
        expect(
          (await queue.getById(draft.localId))!.needsSubmissionCheck,
          isTrue,
        );
        expect(reportService.submittedTitles, isEmpty);
      },
    );

    test('server success stays successful after disk failure and cleanup never resubmits', () async {
      final failing = _FailingCache(cacheService);
      final safe = OfflineSyncService(
        reportService: reportService,
        cacheService: failing,
        pendingQueue: queue,
        safeMode: true,
        currentUserId: () => 'user-a',
        onlineProbe: () async => true,
      );
      final result = await safe.submitReportOrQueue(
        reporterId: 'user-a',
        categoryKey: 'facilities',
        title: 'Accepted',
        location: 'Library',
        description: 'Broken',
      );
      expect(result.isSubmittedOnline, isTrue);
      final pending = (await queue.listForUser('user-a')).single;
      expect(pending.confirmedReportId, result.submittedReport!.id);
      reportService.knownReport = result.submittedReport;
      failing.fail = false;
      await safe.flushPendingReports('user-a');
      expect(await queue.listForUser('user-a'), isEmpty);
      expect(reportService.submittedTitles, ['Accepted']);
    });

    test('account change during an upload cannot publish or resend another account data', () async {
      var identity = 'user-a';
      final response = Completer<IncidentReportModel>();
      final started = Completer<void>();
      reportService.onSubmit = (_, _) {
        started.complete();
        return response.future;
      };
      final safe = OfflineSyncService(
        reportService: reportService,
        cacheService: cacheService,
        pendingQueue: queue,
        safeMode: true,
        currentUserId: () => identity,
        onlineProbe: () async => true,
      );
      final request = safe.submitReportOrQueue(
        reporterId: 'user-a',
        categoryKey: 'facilities',
        title: 'Old account',
        location: 'Library',
        description: 'Broken',
      );
      final rejected = expectLater(request, throwsA(isA<DatabaseException>()));
      await started.future;
      identity = 'user-b';
      response.complete(
        _makeReport(
          id: 'old',
          code: 'UTS-old',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: now,
        ),
      );
      await rejected;
      expect(reportService.submittedTitles, ['Old account']);
      await safe.flushPendingReports('user-b');
      expect(reportService.submittedTitles, ['Old account']);
      expect(await queue.listForUser('user-b'), isEmpty);
    });

    test(
      'guarded cache refuses another account and wrong-owner server rows',
      () async {
        final guarded = OfflineCacheService(
          database: offlineDb,
          currentUserId: () => 'user-a',
          reportService: reportService,
        );
        await expectLater(
          guarded.getMyReportsPage(userId: 'user-b'),
          throwsA(isA<DatabaseException>()),
        );
        await expectLater(
          guarded.upsertCachedReport(
            'user-a',
            _makeReport(
              id: 'wrong',
              code: 'UTS-wrong',
              userId: 'user-b',
              status: DbReportStatus.pending,
              createdAt: now,
            ),
          ),
          throwsA(isA<DatabaseException>()),
        );
        final db = await offlineDb.open();
        expect(await db.query('cached_reports'), isEmpty);
      },
    );

    test(
      'complete refreshed history removes deleted reports from cache',
      () async {
        final a = _makeReport(
          id: 'a',
          code: 'UTS-a',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: now,
        );
        final b = _makeReport(
          id: 'b',
          code: 'UTS-b',
          userId: 'user-a',
          status: DbReportStatus.pending,
          createdAt: now,
        );
        await cacheService.replaceReportsSnapshot('user-a', [a, b]);
        await cacheService.replaceReportsSnapshot('user-a', [b]);
        reportService.getError = const SocketException('offline');
        expect(
          (await cacheService.getMyReportsPage(userId: 'user-a')).data.items
              .map((r) => r.id),
          ['b'],
        );
        await cacheService.replaceReportsSnapshot('user-a', []);
        final db = await offlineDb.open();
        expect(await db.query('cached_reports'), isEmpty);
      },
    );

    test('reports UI adapter restores cached records with partial-history metadata', () async {
      final item = _makeReport(
        id: 'a',
        code: 'UTS-a',
        userId: 'user-a',
        status: DbReportStatus.pending,
        createdAt: now,
      );
      reportService.nextPage = PaginatedResult(
        items: [item],
        totalCount: 1,
        hasMore: false,
        limit: 100,
        offset: 0,
      );
      final adapter = SupabaseStudentReportsGateway(
        service: reportService,
        cache: cacheService,
        currentStudentId: () => 'user-a',
      );
      expect((await adapter.load('user-a')).single.id, 'UTS-a');
      reportService.getError = const SocketException('offline');
      expect((await adapter.load('user-a')).single.id, 'UTS-a');
      expect(adapter.readStatusFor('user-a').offline, isTrue);
      expect(adapter.readStatusFor('user-a').partial, isTrue);
      expect(adapter.readStatusFor('user-b').offline, isFalse);
    });

    test(
      'online chat refresh reconciles deletions and offline chat cannot send',
      () async {
        ChatMessageRecord message(String id) => ChatMessageRecord(
          id: id,
          channelId: 'room',
          senderId: 'other',
          senderAlias: 'Student 1',
          senderRole: UserRole.user,
          body: id,
          sentAt: now,
        );
        chatService.messages = [message('deleted'), message('keep')];
        final adapter = SupabaseStudentChatGateway(
          service: chatService,
          cache: cacheService,
          currentStudentId: () => 'user-a',
        );
        final room = await adapter.openCommunity('user-a');
        await room.load();
        chatService.messages = [message('keep')];
        await room.load();
        chatService.nextError = const SocketException('offline');
        final reopened = await adapter.openCommunity('user-a');
        final page = await reopened.load();
        expect(page.offline, isTrue);
        expect(page.messages.map((m) => m.id), ['keep']);
        await expectLater(
          reopened.send('Cannot send offline'),
          throwsStateError,
        );
        expect(
          await cacheService.cachedChannelId(
            'user-b',
            ChatChannelType.community,
          ),
          isNull,
        );
        await cacheService.removeCachedSender('user-a', 'other');
        expect(
          await cacheService.cachedChannelId(
            'user-a',
            ChatChannelType.community,
          ),
          isNull,
        );
      },
    );

    test(
      'offline ranking adapter restores only the current students saved rank',
      () async {
        authService.nextProfile = ProfileModel(
          id: 'user-a',
          email: 'a@student.uts.edu.my',
          displayName: 'A',
          publicAlias: 'Alias',
          role: UserRole.user,
          createdAt: now,
          updatedAt: now,
        );
        leaderboardService.monthly = const LeaderboardRecord(
          profileId: 'user-a',
          rank: 4,
          publicAlias: 'Alias',
          points: 30,
          verifiedContributions: 2,
        );
        await cacheService.getProfileAndRanks('user-a');
        authService.nextError = const SocketException('offline');
        leaderboardService.nextError = const SocketException('offline');
        final adapter = SupabaseStudentLeaderboardGateway(
          service: leaderboardService,
          cache: cacheService,
          currentStudentId: () => 'user-a',
        );
        final snapshot = await adapter.load('user-a');
        expect(snapshot.offline, isTrue);
        expect(snapshot.personalOnly, isTrue);
        expect(snapshot.rankings, isEmpty);
        expect(snapshot.currentStudentEntries[RankingPeriod.monthly]!.rank, 4);
      },
    );

    test('report form gets cached categories and durable queue is not a server confirmation', () async {
      categoryService.categories = [
        CategoryMappingModel(
          categoryKey: 'facilities',
          displayLabel: 'Facilities',
          department: AdminDepartment.facilities,
          isActive: true,
          createdAt: now,
        ),
      ];
      await cacheService.getActiveReportCategories();
      categoryService.nextError = const SocketException('offline');
      final safe = OfflineSyncService(
        reportService: reportService,
        cacheService: cacheService,
        pendingQueue: queue,
        safeMode: true,
        currentUserId: () => 'user-a',
        onlineProbe: () async => false,
      );
      final services = StudentOfflineServices(
        cache: cacheService,
        queue: queue,
        sync: safe,
        currentUserId: () => 'user-a',
      );
      final adapter = SupabaseStudentReportSubmissionGateway(
        reports: reportService,
        offlineServices: services,
        currentStudentId: () => 'user-a',
      );
      final vm = ReportSubmissionViewModel(
        studentId: 'user-a',
        gateway: adapter,
        sessionActive: () => true,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      expect(vm.categories.single.key, 'facilities');
      expect(
        await vm.submit(
          const ReportDraft(
            title: 'Offline',
            categoryKey: 'facilities',
            location: 'Library',
            description: 'Broken light',
          ),
        ),
        isFalse,
      );
      expect(vm.queued, isNotNull);
      expect(vm.confirmed, isNull);
      expect(vm.unconfirmed, isFalse);
      expect(reportService.submittedTitles, isEmpty);
    });
  });
}
