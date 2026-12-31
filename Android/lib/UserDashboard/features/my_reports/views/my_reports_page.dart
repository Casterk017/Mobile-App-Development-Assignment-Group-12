import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';
import '../view_models/my_reports_view_model.dart';
import '../widgets/report_history_card.dart';
import 'report_details_page.dart';

class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key, required this.viewModel});

  /// Externally owned: the host disposes the ViewModel.
  final MyReportsViewModel viewModel;
  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  int _tab = 0;
  final _search = TextEditingController();
  @override
  bool get wantKeepAlive => true;
  @override
  void dispose() {
    _scrollController.dispose();
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _search.clear();
    widget.viewModel.clearFilters();
  }

  Future<void> _filters() => showCampusSheet<void>(
    context: context,
    title: CampusStrings.of(context).t('filters'),
    child: ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) =>
          _ReportFilters(vm: widget.viewModel, onClear: _clear),
    ),
    footer: FilledButton(
      key: const ValueKey('done-report-filters'),
      onPressed: () => Navigator.pop(context),
      child: Text(CampusStrings.of(context).t('reportDone')),
    ),
  );
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = CampusStrings.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final filterButton = OutlinedButton.icon(
          key: const ValueKey('report-filters'),
          onPressed: _filters,
          icon: Badge(
            key: const ValueKey('active-report-filters'),
            isLabelVisible: vm.activeFilterCount > 0,
            label: Text('${vm.activeFilterCount}'),
            child: const Icon(Icons.tune, size: 18),
          ),
          label: Text(s.t('filters')),
        );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _RefreshReports(
              vm: vm,
              child: ListView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: StudentHeading(title: s.t('compactReports')),
                      ),
                      if (vm.loadReports != null)
                        IconButton(
                          key: const ValueKey('refresh-my-reports'),
                          tooltip: s.t('refresh'),
                          onPressed: vm.loading ? null : vm.refresh,
                          icon: const Icon(Icons.refresh, size: 20),
                        ),
                    ],
                  ),
                  CampusTabs<int>(
                    values: const [0, 1],
                    labels: [s.t('overview'), s.t('history')],
                    selected: _tab,
                    onSelected: (value) => setState(() => _tab = value),
                  ),
                  const SizedBox(height: 16),
                  if (vm.offline || (vm.hasError && vm.hasData))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.cloud_off_outlined, size: 20),
                      title: Text(
                        s.t(vm.offline ? 'offline' : 'refreshFailed'),
                      ),
                      trailing: TextButton(
                        onPressed: vm.refresh,
                        child: Text(s.t('retry')),
                      ),
                    ),
                  if (vm.loading && vm.hasData) const LinearProgressIndicator(),
                  if (_tab == 1) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('report-search'),
                            controller: _search,
                            onChanged: vm.setQuery,
                            decoration: InputDecoration(
                              hintText: s.t('searchReports'),
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: s.t('clearSearch'),
                                      onPressed: () {
                                        _search.clear();
                                        vm.setQuery('');
                                      },
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        filterButton,
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: PopupMenuButton<ReportSort>(
                        key: const ValueKey('history-sort'),
                        initialValue: vm.sort,
                        onSelected: vm.setSort,
                        itemBuilder: (_) => [
                          for (final sort in ReportSort.values)
                            PopupMenuItem(
                              value: sort,
                              child: Text(
                                s.t(
                                  sort == ReportSort.newest
                                      ? 'newest'
                                      : 'oldest',
                                ),
                              ),
                            ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                s.t(
                                  vm.sort == ReportSort.newest
                                      ? 'newest'
                                      : 'oldest',
                                ),
                              ),
                              const Icon(Icons.expand_more, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_tab == 0 &&
                      MediaQuery.textScalerOf(context).scale(1) > 1.3)
                    Align(alignment: Alignment.centerLeft, child: filterButton),
                  if (vm.activeFilterCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (vm.status case final status?)
                            InputChip(
                              label: Text(s.t(status.labelKey)),
                              onDeleted: () => vm.setStatus(null),
                            ),
                          if (vm.category case final category?)
                            InputChip(
                              label: Text(s.reportCategory(category)),
                              onDeleted: () => vm.setCategory(null),
                            ),
                          if (vm.dateRange != null)
                            InputChip(
                              label: Text(s.t('dateRange')),
                              onDeleted: () => vm.setDateRange(null),
                            ),
                          TextButton(
                            key: const ValueKey('clear-report-filters'),
                            onPressed: _clear,
                            child: Text(s.t('clearFilters')),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (vm.loading && !vm.hasData)
                    CampusLoadingRows(label: s.t('loadReports'))
                  else if (vm.hasError && !vm.hasData)
                    StudentStatePanel(
                      icon: Icons.cloud_off_outlined,
                      title: s.t('loadError'),
                      message: s.t('tryAgain'),
                      action: s.t('retry'),
                      onAction: vm.loadReports == null ? null : vm.refresh,
                    )
                  else ...[
                    if (_tab == 0) ...[
                      _ReportOverview(vm: vm),
                      const SizedBox(height: 12),
                      if (MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: filterButton,
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (vm.visibleReports.isEmpty)
                      StudentStatePanel(
                        icon: Icons.inbox_outlined,
                        title: s.t('noReports'),
                        message: s.t('noReportsBody'),
                        action: vm.activeFilterCount > 0
                            ? s.t('clearFilters')
                            : null,
                        onAction: vm.activeFilterCount > 0 ? _clear : null,
                      )
                    else ...[
                      if (_tab == 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            s.t('referenceRecentActivity'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      CampusPanel(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          children: [
                            for (final report
                                in (_tab == 0
                                    ? vm.visibleReports.take(3)
                                    : vm.visibleReports))
                              ReportHistoryCard(
                                report: report,
                                compact: _tab == 0,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        ReportDetailsPage(report: report),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReportFilters extends StatelessWidget {
  const _ReportFilters({required this.vm, required this.onClear});
  final MyReportsViewModel vm;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final range = vm.dateRange;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.t('status'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const ValueKey('filter-status-all'),
              label: Text(s.t('all')),
              selected: vm.status == null,
              onSelected: (_) => vm.setStatus(null),
            ),
            for (final status in ReportStatus.values)
              ChoiceChip(
                key: ValueKey('filter-status-${status.name}'),
                label: Text(s.t(status.labelKey)),
                selected: vm.status == status,
                backgroundColor: status.backgroundColor(context),
                selectedColor: status.backgroundColor(context),
                labelStyle: TextStyle(
                  color: status.displayColor(context),
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: status
                      .displayColor(context)
                      .withValues(alpha: vm.status == status ? .8 : .25),
                ),
                onSelected: (_) => vm.setStatus(status),
              ),
          ],
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<String>(
          key: ValueKey('category-${vm.category}'),
          initialValue: vm.category ?? 'all',
          isExpanded: true,
          decoration: InputDecoration(labelText: s.t('category')),
          items: [
            DropdownMenuItem(value: 'all', child: Text(s.t('all'))),
            for (final category in vm.categories)
              DropdownMenuItem(
                value: category,
                child: Text(s.reportCategory(category)),
              ),
          ],
          onChanged: (value) => vm.setCategory(value == 'all' ? null : value),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.date_range_outlined, size: 18),
          label: Text(
            range == null
                ? s.t('dateRange')
                : '${s.date(range.start, time: false)} \u2013 ${s.date(range.end, time: false)}',
          ),
          onPressed: () async {
            final selected = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100, 12, 31),
              initialDateRange: range,
            );
            if (context.mounted && selected != null) vm.setDateRange(selected);
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<ReportSort>(
          key: ValueKey('sort-${vm.sort}'),
          initialValue: vm.sort,
          isExpanded: true,
          decoration: InputDecoration(labelText: s.t('sort')),
          items: [
            for (final sort in ReportSort.values)
              DropdownMenuItem(
                value: sort,
                child: Text(
                  s.t(sort == ReportSort.newest ? 'newest' : 'oldest'),
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) vm.setSort(value);
          },
        ),
        const SizedBox(height: 12),
        TextButton(onPressed: onClear, child: Text(s.t('clearFilters'))),
      ],
    );
  }
}

Color _chartColor(ReportStatus status, BuildContext context) {
  if (Theme.of(context).brightness == Brightness.dark) {
    return status.displayColor(context);
  }
  return switch (status) {
    ReportStatus.pending => const Color(0xFFF6BC4B),
    ReportStatus.inProgress => const Color(0xFF3B82D0),
    ReportStatus.resolved => const Color(0xFF0C785A),
    ReportStatus.rejected => const Color(0xFFD84A43),
  };
}

class _ReportOverview extends StatelessWidget {
  const _ReportOverview({required this.vm});
  final MyReportsViewModel vm;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final total = vm.submittedReports.length;
    final rate = vm.resolutionPercentage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampusHero(
          key: const ValueKey('report-submission-summary'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.description_outlined, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$total ${s.t('referenceSubmitted')}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final columns = scale > 1.3
                ? 1
                : constraints.maxWidth >= 600
                ? 4
                : constraints.maxWidth >= 260
                ? 2
                : 1;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final status in ReportStatus.values)
                  SizedBox(
                    width:
                        (constraints.maxWidth - (columns - 1) * 10) / columns,
                    child: CampusPanel(
                      key: ValueKey('status-summary-${status.name}'),
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: status.backgroundColor(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              switch (status) {
                                ReportStatus.pending => Icons.schedule_outlined,
                                ReportStatus.inProgress =>
                                  Icons.autorenew_outlined,
                                ReportStatus.resolved =>
                                  Icons.check_circle_outline,
                                ReportStatus.rejected => Icons.error_outline,
                              },
                              size: 19,
                              color: status.displayColor(context),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t(status.labelKey),
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${vm.count(status)}',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(fontSize: 23),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Semantics(
          label: s.t('statusBreakdown'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 10,
              child: total == 0
                  ? ColoredBox(color: theme.colorScheme.outlineVariant)
                  : Row(
                      children: [
                        for (final status in ReportStatus.values)
                          if (vm.count(status) > 0)
                            Expanded(
                              flex: vm.count(status),
                              child: ColoredBox(
                                color: _chartColor(status, context),
                                child: const SizedBox.expand(),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Tooltip(
          message: s.t('resolutionFormula'),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.t('resolution'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Text(
                rate == null ? '?' : '${rate.toStringAsFixed(0)}%',
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RefreshReports extends StatelessWidget {
  const _RefreshReports({required this.vm, required this.child});
  final MyReportsViewModel vm;
  final Widget child;
  @override
  Widget build(BuildContext context) => vm.loadReports == null
      ? child
      : RefreshIndicator(onRefresh: vm.refresh, child: child);
}
