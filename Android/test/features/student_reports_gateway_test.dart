import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';

IncidentReportModel record(
  int index, {
  String owner = 'account-a',
  DbReportStatus? status,
  String category = 'lighting',
}) => IncidentReportModel(
  id: 'uuid-$index',
  reportCode: 'CS-$index',
  reporterId: owner,
  categoryKey: category,
  title: 'Incident $index',
  location: 'Library',
  description: 'Reported concern',
  status: status ?? DbReportStatus.values[index % 4],
  isGpsVerified: false,
  attachmentPaths: index == 0 ? ['private/photo.jpg'] : const [],
  createdAt: DateTime.utc(2026, 12, 1).add(Duration(minutes: index)),
  submittedAt: DateTime.utc(2026, 12, 1).add(Duration(minutes: index)),
  updatedAt: DateTime.utc(2026, 12, 2),
  updates: [
    ReportUpdateRecord(
      id: 'update-$index',
      reportId: 'uuid-$index',
      status: status ?? DbReportStatus.values[index % 4],
      note: 'Latest update',
      createdAt: DateTime.utc(2026, 12, 2),
    ),
  ],
);

class FakeReportService extends ReportService {
  FakeReportService(this.fetch);
  final Future<PaginatedResult<IncidentReportModel>> Function(
    int limit,
    int offset,
  )
  fetch;
  final offsets = <int>[];
  @override
  Future<PaginatedResult<IncidentReportModel>> getMyReports({
    int limit = 10,
    int offset = 0,
    DbReportStatus? status,
    String? categoryKey,
    String? search,
  }) {
    offsets.add(offset);
    return fetch(limit, offset);
  }
}

PaginatedResult<IncidentReportModel> page(
  List<IncidentReportModel> records, {
  required int total,
  bool more = false,
  int offset = 0,
}) => PaginatedResult(
  items: records,
  totalCount: total,
  hasMore: more,
  limit: 100,
  offset: offset,
);

void main() {
  test(
    'loads all pages before computing counts and resolution percentage',
    () async {
      final data = List.generate(204, record);
      final service = FakeReportService(
        (limit, offset) async => page(
          data.skip(offset).take(limit).toList(),
          total: data.length,
          more: offset + limit < data.length,
          offset: offset,
        ),
      );
      final source = SupabaseStudentReportsGateway(service: service);
      final vm = MyReportsViewModel(
        currentStudentId: 'account-a',
        reports: [],
        loadReports: () => source.load('account-a'),
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      expect(service.offsets, [0, 100, 200]);
      expect(vm.submittedReports.length, 204);
      for (final status in ReportStatus.values) {
        expect(vm.count(status), 51);
      }
      expect(vm.resolutionPercentage, 25);
      expect(vm.lastUpdated, isNotNull);
      final first = vm.studentReports.first;
      expect(first.id, 'CS-0');
      expect(first.databaseId, 'uuid-0');
      expect(first.hasAttachment, isTrue);
      expect(first.latestUpdate?.note, 'Latest update');
      expect(first.submissionState, SubmissionState.submitted);
    },
  );

  test(
    'an empty successful load shows no submitted reports and no invented rate',
    () async {
      final source = SupabaseStudentReportsGateway(
        service: FakeReportService((_, _) async => page([], total: 0)),
      );
      final vm = MyReportsViewModel(
        currentStudentId: 'account-a',
        reports: [],
        loadReports: () => source.load('account-a'),
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      expect(vm.hasError, isFalse);
      expect(vm.studentReports, isEmpty);
      expect(vm.resolutionPercentage, isNull);
    },
  );

  test(
    'second-page failure preserves prior data and timestamp, retry replaces it',
    () async {
      var failing = false;
      final service = FakeReportService((_, offset) async {
        if (failing && offset != 0) throw StateError('offline');
        return page(
          [record(offset)],
          total: failing ? 2 : 1,
          more: failing && offset == 0,
          offset: offset,
        );
      });
      final source = SupabaseStudentReportsGateway(service: service);
      final vm = MyReportsViewModel(
        currentStudentId: 'account-a',
        reports: [],
        loadReports: () => source.load('account-a'),
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      final originalTime = vm.lastUpdated;
      failing = true;
      await vm.refresh();
      expect(vm.hasError, isTrue);
      expect(vm.studentReports.length, 1);
      expect(vm.lastUpdated, originalTime);
      failing = false;
      await vm.refresh();
      expect(vm.hasError, isFalse);
    },
  );

  test('rejects another student report rather than publishing it', () async {
    final source = SupabaseStudentReportsGateway(
      service: FakeReportService(
        (_, _) async => page([record(0, owner: 'other')], total: 1),
      ),
    );
    await expectLater(source.load('account-a'), throwsStateError);
  });

  test(
    'rejects a missing owner rather than assigning the signed-in student',
    () async {
      final json = <String, dynamic>{
        'id': 'uuid',
        'report_code': 'CS-1',
        'reporter_id': null,
        'report_updates': <Map<String, dynamic>>[],
        'category_key': 'lighting',
        'title': 'Title',
        'location': 'Library',
        'description': 'Description',
        'status': 'pending',
        'created_at': '2026-12-01T00:00:00Z',
        'submitted_at': '2026-12-01T00:00:00Z',
        'updated_at': '2026-12-01T00:00:00Z',
      };
      final source = SupabaseStudentReportsGateway(
        service: FakeReportService(
          (_, _) async => page([IncidentReportModel.fromJson(json)], total: 1),
        ),
      );
      await expectLater(source.load('account-a'), throwsStateError);
    },
  );

  test('duplicate rows between pages cannot inflate analytics', () async {
    final source = SupabaseStudentReportsGateway(
      service: FakeReportService(
        (_, offset) async =>
            page([record(0)], total: 2, offset: offset, more: offset == 0),
      ),
    );
    await expectLater(source.load('account-a'), throwsStateError);
  });

  test('empty page with hasMore does not loop forever', () async {
    final service = FakeReportService(
      (_, _) async => page([], total: 2, more: true),
    );
    await expectLater(
      SupabaseStudentReportsGateway(service: service).load('account-a'),
      throwsStateError,
    );
    expect(service.offsets, [0]);
  });

  test(
    'changed totals require retry instead of displaying incomplete statistics',
    () async {
      final source = SupabaseStudentReportsGateway(
        service: FakeReportService(
          (_, offset) async => page(
            [record(offset)],
            total: offset == 0 ? 2 : 3,
            offset: offset,
            more: offset == 0,
          ),
        ),
      );
      await expectLater(source.load('account-a'), throwsStateError);
    },
  );

  test('premature pagination end is treated as an error', () async {
    final source = SupabaseStudentReportsGateway(
      service: FakeReportService((_, _) async => page([record(0)], total: 2)),
    );
    await expectLater(source.load('account-a'), throwsStateError);
  });

  test(
    'late results after disposal do not notify a retired account view model',
    () async {
      final result = Completer<List<ReportUiModel>>();
      final vm = MyReportsViewModel(
        currentStudentId: 'account-a',
        reports: [],
        loadReports: () => result.future,
      );
      final loading = vm.refresh();
      vm.dispose();
      result.complete([reportForStudent(record(0))]);
      await loading;
      expect(vm.studentReports, isEmpty);
    },
  );

  test('known categories translate and new backend categories have a safe fallback', () {
    for (final language in ['en', 'ms', 'zh']) {
      final s = CampusStrings(Locale(language));
      expect(s.reportCategory('parking'), isNotEmpty);
      expect(s.reportCategory('security'), isNotEmpty);
      expect(s.reportCategory('new_category'), 'new category');
    }
  });
}
