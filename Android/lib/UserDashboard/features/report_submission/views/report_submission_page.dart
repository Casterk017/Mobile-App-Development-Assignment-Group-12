import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/report_draft.dart';
import '../widgets/report_submission_receipt.dart';
import '../widgets/report_evidence_editor.dart';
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
  });

  /// This route owns and disposes its form ViewModel.
  final ReportSubmissionViewModel viewModel;
  final ReportPinSelection? pin;
  final Future<void> Function()? onCheckHistory;
  final ScrollController? scrollController;
  final bool asSheet;
  final VoidCallback? onViewLocationDetails;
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
    if (!_dirty || vm.confirmed != null) {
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
        Widget section(String number, String title) => Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Text(number, style: theme.textTheme.titleSmall),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            ],
          ),
        );
        return PopScope(
          canPop:
              _allowPop ||
              receipt != null ||
              (!_dirty && !vm.busy && !_reviewing),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) unawaited(_exit());
          },
          child: Scaffold(
            appBar: AppBar(
              title: receipt == null ? Text(s.t('reportIncident')) : null,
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
            bottomNavigationBar: receipt != null
                ? null
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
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
                  child: receipt != null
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
                            padding: const EdgeInsets.all(20),
                            children: [
                              if (_pin != null &&
                                  widget.onViewLocationDetails != null) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    key: const ValueKey(
                                      'report-location-details',
                                    ),
                                    onPressed: vm.busy
                                        ? null
                                        : widget.onViewLocationDetails,
                                    icon: const Icon(
                                      Icons.info_outline,
                                      size: 18,
                                    ),
                                    label: Text(s.t('mapLocationDetails')),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              section('1', s.t('designIncidentDetails')),
                              TextFormField(
                                key: const ValueKey('report-title-input'),
                                controller: _title,
                                enabled: !vm.submitting,
                                maxLength: 120,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: s.t('reportTitleLabel'),
                                  counterText: '',
                                ),
                                validator: (value) => _validate(value, 120),
                              ),
                              const SizedBox(height: 20),
                              if (vm.loading) const LinearProgressIndicator(),
                              if (vm.loadFailed ||
                                  (!vm.loading && vm.categories.isEmpty)) ...[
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
                              DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'report-category-${vm.categories.map((c) => c.key).join(',')}',
                                ),
                                initialValue:
                                    vm.categories.any((c) => c.key == _category)
                                    ? _category
                                    : null,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: s.t('category'),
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
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: vm.loading || vm.submitting
                                    ? null
                                    : (value) =>
                                          setState(() => _category = value),
                                validator: (value) =>
                                    value == null ||
                                        !vm.categories.any(
                                          (c) => c.key == value,
                                        )
                                    ? s.t('reportFieldRequired')
                                    : null,
                              ),
                              const SizedBox(height: 20),
                              TextFormField(
                                key: const ValueKey('report-location-input'),
                                controller: _location,
                                enabled: !vm.submitting,
                                readOnly: _pin != null,
                                maxLength: 200,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: s.t('location'),
                                  counterText: '',
                                  prefixIcon: const Icon(
                                    Icons.location_on_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) => _validate(value, 200),
                              ),
                              if (_pin != null)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    key: const ValueKey('clear-report-pin'),
                                    onPressed: vm.submitting
                                        ? null
                                        : () => setState(() => _pin = null),
                                    child: Text(s.t('reportChangeLocation')),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              TextFormField(
                                key: const ValueKey('report-description-input'),
                                controller: _description,
                                enabled: !vm.submitting,
                                minLines: 3,
                                maxLines: 8,
                                maxLength: 2000,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                keyboardType: TextInputType.multiline,
                                decoration: InputDecoration(
                                  labelText: s.t('description'),
                                  alignLabelWithHint: true,
                                ),
                                validator: (value) =>
                                    _validate(value, 2000, multiline: true),
                              ),
                              const SizedBox(height: 20),
                              if (vm.mediaPicker != null ||
                                  vm.locationSource != null)
                                section('2', s.t('designEvidence')),
                              ReportEvidenceEditor(vm: vm),
                              const SizedBox(height: 16),
                              Text(
                                s.t('reportSafetyHint'),
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 12),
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
