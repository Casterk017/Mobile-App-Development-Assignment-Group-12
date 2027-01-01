import '../../../app/student_offline.dart';
import '../widgets/student_outbox_panel.dart';

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';
import '../view_models/my_reports_view_model.dart';
import '../widgets/report_history_card.dart';
import '../widgets/report_overview.dart';
import 'report_details_page.dart';

class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key, required this.viewModel, this.outbox});
  final StudentOutboxController? outbox;

  /// Externally owned: the host disposes the ViewModel.
  final MyReportsViewModel viewModel;
  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _search = TextEditingController();
  // Keep the established tab values; History now opens first.
  int _tab = 1;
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

  void _selectTab(int value) {
    setState(() => _tab = value);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _pickDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: widget.viewModel.dateRange,
    );
    if (mounted && range != null) widget.viewModel.setDateRange(range);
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
        final visible = vm.visibleReports;
        final submitted = visible
            .where((r) => r.submissionState == SubmissionState.submitted)
            .toList();
        final attempts = visible
            .where((r) => r.submissionState != SubmissionState.submitted)
            .toList();
        final initialLoading = vm.loading && !vm.hasData;
        final initialError = vm.hasError && !vm.hasData;
        Widget pad(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: child,
        );
        SliverPadding reports(List<ReportUiModel> values) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: values.length,
            itemBuilder: (context, index) {
              final report = values[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReportHistoryCard(
                  key: ValueKey(
                    'history-report-${report.databaseId ?? report.id}',
                  ),
                  report: report,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportDetailsPage(report: report),
                    ),
                  ),
                ),
              );
            },
          ),
        );
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: _RefreshReports(
                vm: vm,
                child: CustomScrollView(
                  key: const ValueKey('my-reports-scroll'),
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(child: _ReportsHeader(vm: vm)),
                    SliverToBoxAdapter(
                      child: pad(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 12),
                            Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: Theme.of(context).colorScheme
                                    .copyWith(
                                      surface: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer,
                                    ),
                              ),
                              child: CampusTabs<int>(
                                values: const [1, 0],
                                labels: [s.t('history'), s.t('overview')],
                                selected: _tab,
                                onSelected: _selectTab,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (vm.offline || (vm.hasError && vm.hasData))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  key: const ValueKey(
                                    'reports-offline-summary',
                                  ),
                                  children: [
                                    Icon(
                                      Icons.cloud_off_outlined,
                                      size: 17,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        '${s.t(vm.offline ? 'outboxOfflineLabel' : 'refreshFailed')}${vm.lastUpdated == null ? '' : ' \u00b7 ${s.t('outboxUpdated')} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(vm.lastUpdated!.toLocal()), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}'}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                    if (vm.offline)
                                      IconButton(
                                        tooltip: s.t('outboxOfflineInfo'),
                                        onPressed: () => showDialog<void>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: Text(s.t('offline')),
                                            content: Text(
                                              '${s.t('offlineHistoryPartial')}${vm.lastUpdated == null ? '' : '\n\n${s.t('offlineLastSynced')}: ${s.date(vm.lastUpdated!)}'}',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                child: Text(s.t('close')),
                                              ),
                                            ],
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.info_outline,
                                          size: 19,
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: s.t('retry'),
                                      onPressed: vm.refresh,
                                      icon: const Icon(Icons.refresh, size: 19),
                                    ),
                                  ],
                                ),
                              ),
                            if (vm.loading && vm.hasData)
                              const LinearProgressIndicator(),
                            if (_tab == 1) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const ValueKey('report-search'),
                                      controller: _search,
                                      onChanged: vm.setQuery,
                                      decoration: InputDecoration(
                                        hintText: s.t('reportsSearchHint'),
                                        prefixIcon: const Icon(
                                          Icons.search,
                                          size: 20,
                                        ),
                                        suffixIcon: _search.text.isEmpty
                                            ? null
                                            : IconButton(
                                                tooltip: s.t('clearSearch'),
                                                onPressed: () {
                                                  _search.clear();
                                                  vm.setQuery('');
                                                },
                                                icon: const Icon(
                                                  Icons.close,
                                                  size: 18,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _filterButton(context),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _StatusFilters(vm: vm),
                            ] else
                              _overviewFilters(context),
                            if (vm.activeFilterCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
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
                                      key: const ValueKey(
                                        'clear-report-filters',
                                      ),
                                      onPressed: _clear,
                                      child: Text(s.t('clearFilters')),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.outbox != null)
                      StudentOutboxPanel(controller: widget.outbox!),
                    SliverToBoxAdapter(
                      child: ListenableBuilder(
                        listenable: widget.outbox ?? widget.viewModel,
                        builder: (context, _) => pad(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_tab == 1)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 2,
                                    bottom: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.t(
                                            widget.outbox?.drafts.isNotEmpty ==
                                                    true
                                                ? 'outboxSubmittedReports'
                                                : 'reportsYourReports',
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(child: _HistorySort(vm: vm)),
                                    ],
                                  ),
                                )
                              else
                                const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (initialLoading)
                      SliverToBoxAdapter(
                        child: pad(
                          CampusLoadingRows(label: s.t('loadReports')),
                        ),
                      )
                    else if (initialError)
                      SliverToBoxAdapter(
                        child: pad(
                          StudentStatePanel(
                            icon: Icons.cloud_off_outlined,
                            title: s.t('loadError'),
                            message: s.t('tryAgain'),
                            action: s.t('retry'),
                            onAction: vm.loadReports == null
                                ? null
                                : vm.refresh,
                          ),
                        ),
                      )
                    else ...[
                      if (_tab == 0)
                        SliverToBoxAdapter(
                          child: pad(
                            ReportOverview(
                              vm: vm,
                              onHistory: () => _selectTab(1),
                            ),
                          ),
                        ),
                      if (visible.isEmpty)
                        SliverToBoxAdapter(
                          child: pad(
                            StudentStatePanel(
                              icon: Icons.inbox_outlined,
                              title: s.t('noReports'),
                              message: s.t('noReportsBody'),
                              action: vm.activeFilterCount > 0
                                  ? s.t('clearFilters')
                                  : null,
                              onAction: vm.activeFilterCount > 0
                                  ? _clear
                                  : null,
                            ),
                          ),
                        )
                      else if (_tab == 1) ...[
                        reports(submitted),
                        if (attempts.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: pad(
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  s.t('reportsNotSubmitted'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                            ),
                          ),
                          reports(attempts),
                        ],
                      ],
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _filterButton(BuildContext context) {
    final vm = widget.viewModel;
    return IconButton.outlined(
      key: const ValueKey('report-filters'),
      tooltip: CampusStrings.of(context).t('filters'),
      onPressed: _filters,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer
            .withValues(alpha: .45),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Badge(
        key: const ValueKey('active-report-filters'),
        isLabelVisible: vm.activeFilterCount > 0,
        label: Text('${vm.activeFilterCount}'),
        child: const Icon(Icons.tune, size: 21),
      ),
    );
  }

  Widget _overviewFilters(BuildContext context) {
    final s = CampusStrings.of(context);
    final vm = widget.viewModel;
    final date = PopupMenuButton<int>(
      key: const ValueKey('overview-date-filter'),
      tooltip: s.t('dateRange'),
      onSelected: (value) {
        if (value == 0) {
          vm.setDateRange(null);
        } else {
          _pickDates();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 0, child: Text(s.t('reportsAllDates'))),
        PopupMenuItem(value: 1, child: Text(s.t('dateRange'))),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                vm.dateRange == null
                    ? s.t('reportsAllDates')
                    : '${s.date(vm.dateRange!.start, time: false)} \u2013 ${s.date(vm.dateRange!.end, time: false)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
    final category = DropdownButtonFormField<String>(
      key: ValueKey('overview-category-${vm.category}'),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
      initialValue: vm.category ?? 'all',
      isExpanded: true,
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
      items: [
        DropdownMenuItem(
          value: 'all',
          child: Text(
            s.t('reportsAllCategories'),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final category in vm.categories)
          DropdownMenuItem(
            value: category,
            child: Text(
              s.reportCategory(category),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => vm.setCategory(value == 'all' ? null : value),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
            constraints.maxWidth < 330) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: date),
                  const SizedBox(width: 8),
                  _filterButton(context),
                ],
              ),
              const SizedBox(height: 8),
              category,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: date),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: category),
            const SizedBox(width: 8),
            _filterButton(context),
          ],
        );
      },
    );
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader({required this.vm});
  final MyReportsViewModel vm;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('reports-gradient-header'),
      constraints: const BoxConstraints(minHeight: 84),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.brightness == Brightness.dark
              ? const [Color(0xFF07513F), Color(0xFF098B69)]
              : const [Color(0xFF07513F), Color(0xFF0BA67B)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      child: Row(
        children: [
          const Icon(Icons.assignment_outlined, size: 30, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.t('compactReports'),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (vm.loadReports != null)
            IconButton(
              key: const ValueKey('refresh-my-reports'),
              tooltip: s.t('refresh'),
              onPressed: vm.loading ? null : vm.refresh,
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
              ),
              icon: const Icon(Icons.refresh, size: 24),
            ),
        ],
      ),
    );
  }
}

class _StatusFilters extends StatelessWidget {
  const _StatusFilters({required this.vm});
  final MyReportsViewModel vm;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final choices = vm.statusFilterReports;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    Widget choice(ReportStatus? status) {
      final selected = vm.status == status;
      final accent = status == null
          ? colors.primary
          : reportStatusAccent(status);
      final count = status == null
          ? choices.length
          : choices
                .where(
                  (r) =>
                      r.submissionState == SubmissionState.submitted &&
                      r.status == status,
                )
                .length;
      final background = selected
          ? colors.primary
          : status == null
          ? colors.surface
          : Color.alphaBlend(
              accent.withValues(alpha: dark ? .17 : .10),
              colors.surface,
            );
      final foreground = selected ? colors.onPrimary : colors.onSurface;
      return Semantics(
        selected: selected,
        child: TextButton(
          key: ValueKey('quick-status-${status?.name ?? "all"}'),
          onPressed: () => vm.setStatus(status),
          style: TextButton.styleFrom(
            alignment: AlignmentDirectional.centerStart,
            foregroundColor: foreground,
            backgroundColor: background,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: selected
                    ? colors.primary
                    : accent.withValues(alpha: dark ? .45 : .30),
              ),
            ),
          ),
          child: Row(
            children: [
              if (status != null) ...[
                Icon(
                  Icons.circle,
                  size: 9,
                  color: selected ? foreground : accent,
                ),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  s.t(status?.labelKey ?? 'reportFilterAll'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: foreground,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? foreground.withValues(alpha: .14)
                      : accent.withValues(alpha: dark ? .24 : .13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget pair(ReportStatus first, ReportStatus second) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: choice(first)),
          const SizedBox(width: 8),
          Expanded(child: choice(second)),
        ],
      ),
    );

    return CampusPanel(
      key: const ValueKey('report-quick-statuses'),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          choice(null),
          const SizedBox(height: 8),
          pair(ReportStatus.pending, ReportStatus.inProgress),
          const SizedBox(height: 8),
          pair(ReportStatus.resolved, ReportStatus.rejected),
        ],
      ),
    );
  }
}

class _HistorySort extends StatelessWidget {
  const _HistorySort({required this.vm});
  final MyReportsViewModel vm;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return PopupMenuButton<ReportSort>(
      key: const ValueKey('history-sort'),
      tooltip: s.t('sort'),
      initialValue: vm.sort,
      onSelected: vm.setSort,
      itemBuilder: (_) => [
        for (final sort in ReportSort.values)
          PopupMenuItem(
            value: sort,
            child: Text(s.t(sort == ReportSort.newest ? 'newest' : 'oldest')),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                s.t(vm.sort == ReportSort.newest ? 'newest' : 'oldest'),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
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

class _RefreshReports extends StatelessWidget {
  const _RefreshReports({required this.vm, required this.child});
  final MyReportsViewModel vm;
  final Widget child;
  @override
  Widget build(BuildContext context) => vm.loadReports == null
      ? child
      : RefreshIndicator(onRefresh: vm.refresh, child: child);
}
