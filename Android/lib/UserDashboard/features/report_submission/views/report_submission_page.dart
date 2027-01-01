import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/report_draft.dart';
import '../widgets/report_submission_receipt.dart';
import '../widgets/report_evidence_editor.dart';
import '../widgets/report_location_editor.dart';
import '../widgets/report_review_photos.dart';
import '../widgets/report_location_banner.dart';
import '../widgets/report_form_field_row.dart';
import '../view_models/report_submission_view_model.dart';

class ReportSubmissionResult {
  const ReportSubmissionResult({this.viewReports = false});
  final bool viewReports;
}

class ReportSubmissionPage extends StatefulWidget {
  const ReportSubmissionPage({
    super.key,
    required this.viewModel,
    this.pin,
    this.onCheckHistory,
    this.scrollController,
    this.asSheet = false,
    this.onViewLocationDetails,
    this.locationPhoto,
  });

  /// This route owns and disposes its form ViewModel.
  final ReportSubmissionViewModel viewModel;
  final ReportPinSelection? pin;
  final Future<void> Function()? onCheckHistory;
  final ScrollController? scrollController;
  final bool asSheet;
  final VoidCallback? onViewLocationDetails;

  /// Optional image for the selected campus location; blank until supplied.
  /// Separate from the student's incident evidence and never uploaded.
  final Widget? locationPhoto;
  @override
  State<ReportSubmissionPage> createState() => _ReportSubmissionPageState();
}

class _ReportSubmissionPageState extends State<ReportSubmissionPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  late final TextEditingController _location;
  ReportPinSelection? _pin;
  String? _category;
  bool _allowPop = false,
      _reviewing = false,
      _confirmingExit = false,
      _checkingHistory = false;
  bool get _dirty =>
      _title.text.isNotEmpty ||
      _description.text.isNotEmpty ||
      _category != null ||
      _location.text != (widget.pin?.location ?? '') ||
      _pin?.id != widget.pin?.id ||
      widget.viewModel.photos.isNotEmpty ||
      widget.viewModel.reporterLocation != null;
  @override
  void initState() {
    super.initState();
    _pin = widget.pin;
    _location = TextEditingController(text: widget.pin?.location ?? '');
    for (final input in [_title, _description, _location]) {
      input.addListener(_edited);
    }
    unawaited(widget.viewModel.loadCategories());
    unawaited(widget.viewModel.checkRecoveredPhotos());
  }

  void _edited() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final input in [_title, _description, _location]) {
      input.dispose();
    }
    widget.viewModel.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final vm = widget.viewModel;
    if (vm.busy || _reviewing || _confirmingExit) return;
    if (!_dirty || vm.confirmed != null || vm.queued != null) {
      Navigator.of(context).pop();
      return;
    }
    _confirmingExit = true;
    final s = CampusStrings.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('discardTitle')),
        content: Text(s.t('discardReportBody')),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('keepEditing')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            key: const ValueKey('discard-report'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('discardChanges')),
          ),
        ],
      ),
    );
    _confirmingExit = false;
    if (!mounted || discard != true) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  String? _validate(String? value, int limit, {bool multiline = false}) {
    final text = value?.trim() ?? '';
    final s = CampusStrings.of(context);
    if (text.isEmpty) return s.t('reportFieldRequired');
    final invalid = multiline
        ? RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]')
        : RegExp(r'[\x00-\x1F\x7F]');
    if (text.runes.length > limit || invalid.hasMatch(text)) {
      return s.t('reportInvalidField');
    }
    return null;
  }

  Future<void> _checkHistory() async {
    if (_checkingHistory || widget.onCheckHistory == null) return;
    setState(() => _checkingHistory = true);
    try {
      await widget.onCheckHistory!();
    } finally {
      if (mounted) setState(() => _checkingHistory = false);
    }
  }

  Future<void> _submit() async {
    final vm = widget.viewModel;
    if (_reviewing || vm.busy || !_form.currentState!.validate()) return;
    final draft = ReportDraft(
      title: _title.text.trim(),
      categoryKey: _category ?? '',
      location: _location.text.trim(),
      description: _description.text.trim(),
      pinId: _pin?.id,
      photos: List.unmodifiable(vm.photos),
      reporterLocation: vm.reporterLocation,
    );
    if (!draft.valid) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _reviewing = true;
    final s = CampusStrings.of(context);
    final wasUnconfirmed = vm.unconfirmed;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('confirmReportTitle')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(draft.title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Text(draft.location),
              const SizedBox(height: 8),
              Text(s.reportCategory(draft.categoryKey)),
              const SizedBox(height: 8),
              Text('${s.t('reportPhotos')}: ${draft.photos.length}'),
              if (draft.photos.isNotEmpty)
                ReportReviewPhotos(photos: draft.photos),
              const SizedBox(height: 8),
              Text(
                s.t(
                  draft.reporterLocation == null
                      ? 'designGpsNotAttached'
                      : 'designGpsAttached',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.t(
                  wasUnconfirmed ? 'confirmReportRetry' : 'confirmReportBody',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-submit-report'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('submitReport')),
          ),
        ],
      ),
    );
    _reviewing = false;
    if (!mounted || confirmed != true) return;
    await vm.submit(draft, retryAcknowledged: wasUnconfirmed);
    if (mounted && vm.confirmed != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final scroll = widget.scrollController;
        if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final receipt = vm.confirmed;
        final submitButton = FilledButton(
          key: const ValueKey('submit-report'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            textStyle: theme.textTheme.labelLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed:
              vm.loading || vm.busy || vm.loadFailed || vm.categories.isEmpty
              ? null
              : _submit,
          child: Text(
            s.t(vm.submitting ? 'reportSubmitting' : 'reviewSubmitReport'),
          ),
        );
        final submissionNotice = CampusPanel(
          color: theme.brightness == Brightness.dark
              ? const Color(0xFF3B3020)
              : const Color(0xFFFFF5DE),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  s.t('reportSubmissionUnconfirmed'),
                  style: TextStyle(
                    color: theme.brightness == Brightness.dark
                        ? const Color(0xFFF0CF87)
                        : const Color(0xFF7C5A0C),
                  ),
                ),
              ),
              if (widget.onCheckHistory != null)
                TextButton(
                  key: const ValueKey('check-report-history'),
                  onPressed: _checkingHistory ? null : _checkHistory,
                  child: Text(s.t('viewReports')),
                ),
            ],
          ),
        );
        Widget section(String number, String title) => Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  number,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            ],
          ),
        );
        return PopScope(
          canPop:
              _allowPop ||
              receipt != null ||
              vm.queued != null ||
              (!_dirty && !vm.busy && !_reviewing),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) unawaited(_exit());
          },
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: 48,
              titleTextStyle: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              title: receipt == null ? Text(s.t('reportNewHeading')) : null,
              actions: [
                if (receipt == null)
                  IconButton(
                    key: const ValueKey('report-information'),
                    tooltip: s.t('reportInformation'),
                    icon: const Icon(Icons.info_outline, size: 19),
                    onPressed: () => showCampusSheet<void>(
                      context: context,
                      title: s.t('reportInformation'),
                      child: Text(
                        '${s.t('photoRequirements')}\n\n${s.t('reportGpsHint')}\n\n${s.t('reportSafetyHint')}',
                      ),
                    ),
                  ),
              ],
              leading: widget.asSheet
                  ? IconButton(
                      key: const ValueKey('close-report-sheet'),
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: _exit,
                      icon: const Icon(Icons.close),
                    )
                  : BackButton(onPressed: _exit),
            ),
            bottomNavigationBar: receipt != null || vm.queued != null
                ? null
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: SizedBox(
                            width: double.infinity,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (vm.unconfirmed) ...[
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxHeight: 160,
                                    ),
                                    child: SingleChildScrollView(
                                      child: submissionNotice,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                submitButton,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            body: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: vm.queued != null
                      ? ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            const Icon(Icons.cloud_upload_outlined, size: 48),
                            const SizedBox(height: 16),
                            Text(
                              s.t(
                                vm.queued!.needsSubmissionCheck
                                    ? 'offlineNeedsCheck'
                                    : 'offlineSaved',
                              ),
                              style: theme.textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.t(
                                vm.queued!.needsSubmissionCheck
                                    ? 'offlineNeedsCheckBody'
                                    : 'offlineQueuedBody',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              vm.queued!.title,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(vm.queued!.location),
                            const SizedBox(height: 8),
                            Text(s.date(vm.queued!.createdAt)),
                            const SizedBox(height: 24),
                            FilledButton(
                              key: const ValueKey('queued-view-reports'),
                              onPressed: () => Navigator.pop(
                                context,
                                const ReportSubmissionResult(viewReports: true),
                              ),
                              child: Text(s.t('viewReports')),
                            ),
                          ],
                        )
                      : receipt != null
                      ? ReportSubmissionReceipt(
                          report: receipt,
                          scrollController: widget.scrollController,
                          onViewReports: () => Navigator.pop(
                            context,
                            const ReportSubmissionResult(viewReports: true),
                          ),
                          onDone: () => Navigator.pop(
                            context,
                            const ReportSubmissionResult(),
                          ),
                        )
                      : Form(
                          key: _form,
                          child: ListView(
                            controller: widget.scrollController,
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                            children: [
                              if (_pin != null) ...[
                                ReportLocationBanner(
                                  location: _pin!.location,
                                  photo: widget.locationPhoto,
                                  onViewDetails: widget.onViewLocationDetails,
                                  enabled: !vm.busy,
                                ),
                                const SizedBox(height: 10),
                              ],
                              section('1', s.t('designIncidentDetails')),
                              CampusPanel(
                                key: const ValueKey('report-incident-fields'),
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ReportFormFieldRow(
                                      label: s.t('reportShortTitle'),
                                      multiline: false,
                                      child: TextFormField(
                                        key: const ValueKey(
                                          'report-title-input',
                                        ),
                                        controller: _title,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontSize: 13,
                                              height: 1.35,
                                            ),
                                        enabled: !vm.submitting,
                                        maxLength: 120,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 9,
                                              ),
                                          labelStyle: theme.textTheme.bodySmall
                                              ?.copyWith(fontSize: 13),
                                          counterText: '',
                                        ),
                                        validator: (value) =>
                                            _validate(value, 120),
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    if (vm.loadFailed ||
                                        (!vm.loading &&
                                            vm.categories.isEmpty)) ...[
                                      Text(
                                        s.t(
                                          vm.loadFailed
                                              ? 'reportCategoryLoadFailed'
                                              : 'reportNoCategories',
                                        ),
                                      ),
                                      TextButton(
                                        key: const ValueKey(
                                          'retry-report-categories',
                                        ),
                                        onPressed: vm.loading || vm.submitting
                                            ? null
                                            : vm.loadCategories,
                                        child: Text(s.t('retry')),
                                      ),
                                    ],
                                    ReportFormFieldRow(
                                      label: s.t('category'),
                                      multiline: false,
                                      child: DropdownButtonFormField<String>(
                                        key: ValueKey(
                                          'report-category-${vm.loading ? 'fetching' : vm.categories.map((c) => c.key).join(',')}',
                                        ),
                                        initialValue:
                                            !vm.loading &&
                                                vm.categories.any(
                                                  (c) => c.key == _category,
                                                )
                                            ? _category
                                            : null,
                                        disabledHint: vm.loading
                                            ? Semantics(
                                                liveRegion: true,
                                                label: s.t(
                                                  'reportLoadingCategories',
                                                ),
                                                child: Row(
                                                  key: const ValueKey(
                                                    'report-category-loading',
                                                  ),
                                                  children: [
                                                    SizedBox(
                                                      width: 16,
                                                      height: 16,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: theme
                                                                .colorScheme
                                                                .primary,
                                                          ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Flexible(
                                                      child: Text(
                                                        s.t(
                                                          'reportLoadingCategories',
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: theme
                                                            .textTheme
                                                            .bodyMedium
                                                            ?.copyWith(
                                                              fontSize: 13,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : null,
                                        icon: vm.loading
                                            ? const SizedBox.shrink()
                                            : const Icon(Icons.arrow_drop_down),
                                        isExpanded: true,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(fontSize: 13),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 9,
                                              ),
                                          labelStyle: theme.textTheme.bodySmall
                                              ?.copyWith(fontSize: 13),
                                        ),
                                        items: vm.categories
                                            .map(
                                              (c) => DropdownMenuItem(
                                                value: c.key,
                                                child: Text(
                                                  CampusStrings.translations
                                                          .containsKey(c.key)
                                                      ? s.reportCategory(c.key)
                                                      : c.label,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: vm.loading || vm.submitting
                                            ? null
                                            : (value) => setState(
                                                () => _category = value,
                                              ),
                                        validator: (value) =>
                                            value == null ||
                                                !vm.categories.any(
                                                  (c) => c.key == value,
                                                )
                                            ? s.t('reportFieldRequired')
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    ReportFormFieldRow(
                                      label: s.t('location'),
                                      multiline: false,
                                      child: TextFormField(
                                        key: const ValueKey(
                                          'report-location-input',
                                        ),
                                        controller: _location,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontSize: 13,
                                              height: 1.35,
                                            ),
                                        enabled: !vm.submitting,
                                        readOnly: _pin != null,
                                        maxLength: 200,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 9,
                                              ),
                                          labelStyle: theme.textTheme.bodySmall
                                              ?.copyWith(fontSize: 13),
                                          counterText: '',
                                          suffixIcon: _pin == null
                                              ? null
                                              : IconButton(
                                                  key: const ValueKey(
                                                    'clear-report-pin',
                                                  ),
                                                  tooltip: s.t(
                                                    'reportChangeLocation',
                                                  ),
                                                  onPressed: vm.submitting
                                                      ? null
                                                      : () => setState(
                                                          () => _pin = null,
                                                        ),
                                                  icon: const Icon(
                                                    Icons
                                                        .edit_location_alt_outlined,
                                                    size: 17,
                                                  ),
                                                ),
                                        ),
                                        validator: (value) =>
                                            _validate(value, 200),
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    ReportFormFieldRow(
                                      label: s.t('description'),
                                      multiline: true,
                                      child: TextFormField(
                                        key: const ValueKey(
                                          'report-description-input',
                                        ),
                                        controller: _description,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontSize: 13,
                                              height: 1.35,
                                            ),
                                        enabled: !vm.submitting,
                                        minLines: 2,
                                        maxLines: 5,
                                        maxLength: 2000,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        keyboardType: TextInputType.multiline,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 9,
                                              ),
                                          labelStyle: theme.textTheme.bodySmall
                                              ?.copyWith(fontSize: 13),
                                          alignLabelWithHint: true,
                                          counterText: '',
                                        ),
                                        validator: (value) => _validate(
                                          value,
                                          2000,
                                          multiline: true,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (vm.locationSource != null) ...[
                                section('2', s.t('location')),
                                CampusPanel(
                                  key: const ValueKey('report-gps-panel'),
                                  padding: const EdgeInsets.all(10),
                                  child: ReportLocationEditor(vm: vm),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (vm.mediaPicker != null) ...[
                                section(
                                  vm.locationSource == null ? '2' : '3',
                                  s.t('reportEvidenceHeading'),
                                ),
                                CampusPanel(
                                  key: const ValueKey('report-evidence-panel'),
                                  padding: const EdgeInsets.all(10),
                                  child: ReportEvidenceEditor(vm: vm),
                                ),
                              ],
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
