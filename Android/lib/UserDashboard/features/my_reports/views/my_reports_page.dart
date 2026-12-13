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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = CampusStrings.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        if (vm.loading && !vm.hasData) {
          return StudentStatePanel(
            icon: Icons.description_outlined,
            title: s.t('loadReports'),
            message: '',
            loading: true,
          );
        }
        if (vm.hasError && !vm.hasData) {
          return SingleChildScrollView(
            child: StudentStatePanel(
              icon: Icons.cloud_off_outlined,
              title: s.t('loadError'),
              message: s.t('tryAgain'),
              action: s.t('retry'),
              onAction: vm.loadReports == null ? null : vm.refresh,
            ),
          );
        }
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: _RefreshReports(
              vm: vm,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  StudentHeading(
                    title: s.t('compactReports'),
                    subtitle: s.t('referenceReportsSubtitle'),
                  ),
                  CampusTabs<int>(
                    values: const [0, 1],
                    labels: [s.t('overview'), s.t('history')],
                    selected: _tab,
                    onSelected: (value) => setState(() => _tab = value),
                  ),
                  const SizedBox(height: 24),
                  if (vm.lastUpdated case final updated?)
                    Text(
                      '${s.t('lastUpdated')}: ${s.date(updated)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (vm.offline)
                    ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: Text(s.t('offline')),
                    ),
                  if (vm.loading) const LinearProgressIndicator(),
                  if (vm.hasError)
                    ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: Text(s.t('refreshFailed')),
                      trailing: IconButton(
                        tooltip: s.t('retry'),
                        onPressed: vm.refresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  if (_tab == 0) ...[
                    _ReportOverview(vm: vm),
                    const SizedBox(height: 8),
                  ],
                  if (_tab == 1) ...[
                    TextField(
                      key: const ValueKey('report-search'),
                      controller: _search,
                      onChanged: vm.setQuery,
                      decoration: InputDecoration(
                        hintText: s.t('searchReports'),
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          tooltip: s.t('clearSearch'),
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _search.clear();
                            vm.setQuery('');
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _OverviewFilters(
                      vm: vm,
                      showClear: false,
                      onClear: () {
                        _search.clear();
                        vm.clearFilters();
                      },
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        PopupMenuButton<ReportSort>(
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
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${s.t('sort')}: ${s.t(vm.sort == ReportSort.newest ? 'newest' : 'oldest')}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const Icon(Icons.keyboard_arrow_down, size: 16),
                              ],
                            ),
                          ),
                        ),

                        if (vm.activeFilterCount > 0)
                          TextButton(
                            key: const ValueKey('clear-report-filters'),
                            onPressed: () {
                              _search.clear();
                              vm.clearFilters();
                            },
                            child: Text(s.t('clearFilters')),
                          ),
                        IconButton.outlined(
                          key: const ValueKey('report-filters'),
                          icon: Semantics(
                            label:
                                '${vm.activeFilterCount} ${s.t('activeFilters')}',
                            child: Badge(
                              key: const ValueKey('active-report-filters'),
                              isLabelVisible: vm.activeFilterCount > 0,
                              label: Text('${vm.activeFilterCount}'),
                              child: const Icon(Icons.tune),
                            ),
                          ),
                          tooltip: s.t('filters'),
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(s.t('filters')),
                              content: SizedBox(
                                width: 680,
                                child: SingleChildScrollView(
                                  child: ListenableBuilder(
                                    listenable: vm,
                                    builder: (context, _) => _ReportFilters(
                                      vm: vm,
                                      onClear: () {
                                        _search.clear();
                                        vm.clearFilters();
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(s.t('close')),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    _OverviewFilters(
                      vm: vm,
                      onClear: () {
                        _search.clear();
                        vm.clearFilters();
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 20),
                  if (_tab == 0) ...[
                    Text(
                      s.t('referenceRecentActivity'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    CampusPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        children: [
                          for (final report in vm.visibleReports.take(3))
                            ReportHistoryCard(
                              report: report,
                              compact: true,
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
                  ] else ...[
                    if (vm.visibleReports.isEmpty)
                      StudentStatePanel(
                        icon: Icons.inbox_outlined,
                        title: s.t('noReports'),
                        message: s.t('noReportsBody'),
                        action: s.t('clearFilters'),
                        onAction: () {
                          _search.clear();
                          vm.clearFilters();
                        },
                      ),
                    for (final report in vm.visibleReports) ...[
                      ReportHistoryCard(
                        report: report,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportDetailsPage(report: report),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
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
  final VoidCallback onClear;
  final MyReportsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final range = vm.dateRange;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth >= 600
                    ? (constraints.maxWidth - 24) / 3
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: width,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('status-${vm.status}'),
                        initialValue: vm.status?.name ?? 'all',
                        isExpanded: true,
                        decoration: InputDecoration(labelText: s.t('status')),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(s.t('all')),
                          ),
                          for (final status in ReportStatus.values)
                            DropdownMenuItem(
                              value: status.name,
                              child: Text(
                                s.t(status.labelKey),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => vm.setStatus(
                          value == 'all'
                              ? null
                              : ReportStatus.values.byName(value!),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('category-${vm.category}'),
                        initialValue: vm.category ?? 'all',
                        isExpanded: true,
                        decoration: InputDecoration(labelText: s.t('category')),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(s.t('all')),
                          ),
                          for (final category in vm.categories)
                            DropdownMenuItem(
                              value: category,
                              child: Text(
                                s.t(category),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            vm.setCategory(value == 'all' ? null : value),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: DropdownButtonFormField<ReportSort>(
                        key: ValueKey('sort-${vm.sort}'),
                        initialValue: vm.sort,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: s.t('sort')),
                        items: [
                          for (final sort in ReportSort.values)
                            DropdownMenuItem(
                              value: sort,
                              child: Text(
                                s.t(
                                  sort == ReportSort.newest
                                      ? 'newest'
                                      : 'oldest',
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => vm.setSort(value!),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(
                    range == null
                        ? s.t('dateRange')
                        : '${s.date(range.start, time: false)} – ${s.date(range.end, time: false)}',
                  ),
                  onPressed: () async {
                    final selected = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100, 12, 31),
                      initialDateRange: range,
                    );
                    if (context.mounted && selected != null) {
                      vm.setDateRange(selected);
                    }
                  },
                ),
                TextButton(
                  onPressed: onClear,
                  child: Text(s.t('clearFilters')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewFilters extends StatelessWidget {
  const _OverviewFilters({
    required this.vm,
    required this.onClear,
    this.showClear = true,
  });
  final MyReportsViewModel vm;
  final VoidCallback onClear;
  final bool showClear;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    Widget menu<T>(
      String label,
      T selected,
      List<PopupMenuEntry<T>> items,
      ValueChanged<T> onSelected,
    ) => PopupMenuButton<T>(
      initialValue: selected,
      itemBuilder: (_) => items,
      onSelected: onSelected,
      tooltip: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(width: 10),
            const Icon(Icons.keyboard_arrow_down, size: 16),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            menu<String>(
              s.t('status'),
              vm.status?.name ?? 'all',
              [
                PopupMenuItem(value: 'all', child: Text(s.t('all'))),
                for (final status in ReportStatus.values)
                  PopupMenuItem(
                    value: status.name,
                    child: Text(s.t(status.labelKey)),
                  ),
              ],
              (value) => vm.setStatus(
                value == 'all' ? null : ReportStatus.values.byName(value),
              ),
            ),
            OutlinedButton(
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100, 12, 31),
                  initialDateRange: vm.dateRange,
                );
                if (range != null && context.mounted) vm.setDateRange(range);
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.t('dateRange'), style: theme.textTheme.bodySmall),
                  const SizedBox(width: 8),
                  const Icon(Icons.keyboard_arrow_down, size: 16),
                ],
              ),
            ),
            menu<String>(s.t('category'), vm.category ?? 'all', [
              PopupMenuItem(value: 'all', child: Text(s.t('all'))),
              for (final category in vm.categories)
                PopupMenuItem(value: category, child: Text(s.t(category))),
            ], (value) => vm.setCategory(value == 'all' ? null : value)),
          ],
        ),
        if (showClear && vm.activeFilterCount > 0)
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
    ReportStatus.inProgress => const Color(0xFF96DDC1),
    ReportStatus.resolved => const Color(0xFF0C785A),
    ReportStatus.rejected => const Color(0xFFC7CECD),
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
    return CampusPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$total', style: theme.textTheme.headlineMedium),
                    Text(
                      s.t('referenceSubmitted'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.only(left: 16),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rate == null
                            ? '\u2014'
                            : '${rate.toStringAsFixed(0)}% ${s.t('referenceResolved')}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${vm.count(ReportStatus.resolved)} / $total ${s.t('referenceResolved')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label: s.t('statusBreakdown'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 12,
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
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth >= 300 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.3
                  ? 4
                  : 2;
              return Wrap(
                spacing: 8,
                runSpacing: 12,
                children: [
                  for (final status in ReportStatus.values)
                    SizedBox(
                      width:
                          (constraints.maxWidth - (columns - 1) * 8) / columns,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _chartColor(status, context),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  s.t(status.labelKey),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 10,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${vm.count(status)}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Tooltip(
            message: s.t('resolutionFormula'),
            child: Text(
              rate == null ? s.t('noSubmitted') : s.t('referenceFormula'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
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
