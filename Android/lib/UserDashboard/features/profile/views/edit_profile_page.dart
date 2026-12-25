import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../models/student_profile_ui_model.dart';
import '../data/student_profile_gateway.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.profile, this.onSave});
  final StudentProfileUiModel profile;
  final Future<void> Function(StudentProfileUiModel)? onSave;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _programme;
  bool _saving = false;
  bool _failed = false;
  String _failureKey = 'profileSaveError';
  bool _dirty = false;
  bool _allowPop = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile.displayName)
      ..addListener(_onEdit);
    _phone = TextEditingController(text: widget.profile.phone)
      ..addListener(_onEdit);
    _programme = TextEditingController(text: widget.profile.programme)
      ..addListener(_onEdit);
  }

  void _onEdit() {
    final dirty =
        _name.text != widget.profile.displayName ||
        _phone.text != widget.profile.phone ||
        _programme.text != widget.profile.programme;
    if (_dirty != dirty || _failed) {
      setState(() {
        _dirty = dirty;
        _failed = false;
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _programme.dispose();
    super.dispose();
  }

  Future<void> _confirmExit() async {
    if (_saving || _confirming) return;
    _confirming = true;
    final s = CampusStrings.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('discardTitle')),
        content: Text(s.t('discardBody')),
        actions: [
          FilledButton(
            key: const ValueKey('keep-editing'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('keepEditing')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            key: const ValueKey('discard-profile'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('discardChanges')),
          ),
        ],
      ),
    );
    _confirming = false;
    if (!mounted || discard != true) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _requestExit() {
    if (_saving) return;
    if (_dirty) {
      _confirmExit();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final profile = widget.profile.copyWith(
      displayName: _name.text.trim(),
      phone: _phone.text.trim(),
      programme: _programme.text.trim(),
    );
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.onSave?.call(profile);
      if (!mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(profile);
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failureKey = error is StudentProfileSaveProblem
              ? error.messageKey
              : 'profileSaveError';
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final initials = widget.profile.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first))
        .join()
        .toUpperCase();
    return PopScope(
      canPop: _allowPop || (!_saving && !_dirty),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('editProfile')),
          leading: Navigator.of(context).canPop()
              ? BackButton(onPressed: _requestExit)
              : null,
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Center(
                          child: CircleAvatar(
                            radius: 30,
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                            child: Text(
                              initials,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                key: const ValueKey('profile-name-input'),
                                controller: _name,
                                enabled: !_saving,
                                maxLength: 60,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: s.t('userName'),
                                  counterText: '',
                                ),
                                validator: (value) {
                                  final name = value?.trim() ?? '';
                                  if (name.isEmpty) return s.t('nameRequired');
                                  return name.runes.length > 60 ||
                                          RegExp(r'[\x00-\x1F\x7F]')
                                              .hasMatch(name)
                                      ? s.t('nameInvalid')
                                      : null;
                                },
                              ),
                              const SizedBox(height: 20),
                              TextFormField(
                                key: const ValueKey('profile-phone-input'),
                                controller: _phone,
                                enabled: !_saving,
                                maxLength: 25,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: s.t('phoneOptional'),
                                  helperText: s.t('profileLocalDetail'),
                                  counterText: '',
                                ),
                                validator: (value) {
                                  final phone = value?.trim() ?? '';
                                  final digits = phone.replaceAll(
                                    RegExp(r'[^0-9]'),
                                    '',
                                  );
                                  return phone.isEmpty ||
                                          (RegExp(r'^\+?[0-9 ()-]{6,25}$')
                                                  .hasMatch(phone) &&
                                              digits.length >= 6 &&
                                              digits.length <= 15)
                                      ? null
                                      : s.t('phoneInvalid');
                                },
                              ),
                              const SizedBox(height: 20),
                              TextFormField(
                                key: const ValueKey('profile-programme-input'),
                                controller: _programme,
                                enabled: !_saving,
                                maxLength: 100,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _save(),
                                decoration: InputDecoration(
                                  labelText: s.t('programmeOptional'),
                                  helperText: s.t('profileLocalDetail'),
                                  counterText: '',
                                ),
                                validator: (value) =>
                                    RegExp(r'[\x00-\x1F\x7F]')
                                        .hasMatch(value ?? '')
                                    ? s.t('singleLineRequired')
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 16),
                        _AccountDetail(
                          label: s.t('studentId'),
                          value: widget.profile.studentId.isEmpty
                              ? s.t('notProvided')
                              : widget.profile.studentId,
                        ),
                        const SizedBox(height: 20),
                        _AccountDetail(
                          label: s.t('email'),
                          value: widget.profile.email.isEmpty
                              ? s.t('notProvided')
                              : widget.profile.email,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_failed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                s.t(_failureKey),
                                style: TextStyle(color: scheme.error),
                              ),
                            ),
                          ),
                        FilledButton(
                          key: const ValueKey('save-profile'),
                          onPressed: _saving ? null : _save,
                          child: Text(s.t(_saving ? 'saving' : 'saveChanges')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountDetail extends StatelessWidget {
  const _AccountDetail({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const CampusIconTile(Icons.lock_outline, size: 32),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            SelectableText(value, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ],
  );
}
