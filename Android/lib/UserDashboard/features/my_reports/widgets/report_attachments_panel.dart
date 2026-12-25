import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../data/student_attachment_gateway.dart';

class ReportAttachmentsPanel extends StatefulWidget {
  const ReportAttachmentsPanel({super.key, required this.reportId});
  final String reportId;
  @override
  State<ReportAttachmentsPanel> createState() => _ReportAttachmentsPanelState();
}

class _ReportAttachmentsPanelState extends State<ReportAttachmentsPanel> {
  StudentAttachmentGateway? _gateway;
  String? _studentId;
  List<Uri> _urls = const [];
  bool _loading = true, _failed = false;
  int _generation = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = StudentAttachmentScope.of(context);
    if (_gateway != scope?.gateway || _studentId != scope?.studentId) {
      _gateway = scope?.gateway;
      _studentId = scope?.studentId;
      _urls = [];
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant ReportAttachmentsPanel old) {
    super.didUpdateWidget(old);
    if (old.reportId != widget.reportId) {
      _urls = [];
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final gateway = _gateway;
    final id = _studentId;
    if (gateway == null || id == null) {
      _loading = false;
      _failed = true;
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
      _urls = [];
    });
    try {
      final urls = await gateway.load(id, widget.reportId);
      if (mounted && generation == _generation) setState(() => _urls = urls);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _image(Uri url, {BoxFit fit = BoxFit.cover}) => Image.network(
    url.toString(),
    fit: fit,
    loadingBuilder: (context, child, progress) => progress == null
        ? child
        : const Center(child: CircularProgressIndicator()),
    errorBuilder: (context, _, _) => Center(
      child: TextButton.icon(
        onPressed: _load,
        icon: const Icon(Icons.refresh),
        label: Text(CampusStrings.of(context).t('refreshPhotos')),
      ),
    ),
  );
  Future<void> _open(Uri url) async {
    final generation = _generation;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) {
          return Scaffold(
            backgroundColor: const Color(0xFF141F1B),
            appBar: AppBar(
              backgroundColor: const Color(0xFF141F1B),
              foregroundColor: Colors.white,
              title: Text(CampusStrings.of(context).t('attachment')),
            ),
            body: Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Image.network(
                  url.toString(),
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const Center(child: CircularProgressIndicator()),
                  errorBuilder: (_, _, _) => TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      if (mounted && generation == _generation) _load();
                    },
                    child: Text(CampusStrings.of(context).t('refreshPhotos')),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    ++_generation;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.t('attachment'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_failed)
          Column(
            children: [
              Text(s.t('attachmentLoadFailed')),
              TextButton(
                key: const ValueKey('retry-report-photos'),
                onPressed: _load,
                child: Text(s.t('retry')),
              ),
            ],
          )
        else if (_urls.isEmpty)
          Text(s.t('noAttachment'))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, url) in _urls.indexed)
                Semantics(
                  button: true,
                  label: '${s.t('viewPhoto')} ${index + 1}',
                  child: InkWell(
                    key: ValueKey('view-report-photo-$index'),
                    onTap: () => _open(url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 120,
                        height: 100,
                        child: _image(url),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
