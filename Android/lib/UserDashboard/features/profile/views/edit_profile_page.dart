import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../models/student_profile_ui_model.dart';
import '../data/student_profile_gateway.dart';
import '../data/student_avatar_gateway.dart';
import '../models/student_avatar_photo.dart';
import '../widgets/student_profile_avatar.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.profile,
    this.onSave,
    this.onAvatarChanged,
    this.avatarPicker,
  });
  final StudentProfileUiModel profile;
  final Future<String?> Function(StudentAvatarPhoto?)? onAvatarChanged;
  final StudentAvatarPicker? avatarPicker;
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
  bool _photoBusy = false;
  late String? _avatarUrl;
  String? _avatarError;
  StudentAvatarPhoto? _pendingPhoto;
  bool _avatarDirty = false;
  bool _failed = false;
  String _failureKey = 'profileSaveError';
  bool _dirty = false;
  bool _allowPop = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _avatarUrl = widget.profile.avatarUrl;
    _name = TextEditingController(text: widget.profile.displayName)
      ..addListener(_onEdit);
    _phone = TextEditingController(text: widget.profile.phone)
      ..addListener(_onEdit);
    _programme = TextEditingController(text: widget.profile.programme)
      ..addListener(_onEdit);
  }

  void _onEdit() {
    final dirty =
        _avatarDirty ||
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
    if (_saving || _photoBusy || _confirming) return;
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
    if (_saving || _photoBusy) return;
    if (_dirty) {
      _confirmExit();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _save() async {
    if (_saving || _photoBusy || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    var profile = widget.profile.copyWith(
      displayName: _name.text.trim(),
      phone: _phone.text.trim(),
      programme: _programme.text.trim(),
      avatarUrl: _avatarUrl,
      clearAvatar: _avatarUrl == null,
    );
    setState(() {
      _saving = true;
      _failed = false;
    });
    var detailsSaved = false;
    try {
      await widget.onSave?.call(profile);
      if (!mounted) return;
      detailsSaved = true;
      if (_avatarDirty) {
        final url = await widget.onAvatarChanged!(_pendingPhoto);
        if (!mounted) return;
        _avatarUrl = url;
        _pendingPhoto = null;
        _avatarDirty = false;
        profile = profile.copyWith(avatarUrl: url, clearAvatar: url == null);
      }
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(profile);
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failureKey = detailsSaved && _avatarDirty
              ? 'avatarPartialSave'
              : error is StudentProfileSaveProblem
              ? error.messageKey
              : 'profileSaveError';
          _failed = true;
        });
      }
    }
  }

  Future<void> _photoActions() async {
    if (_photoBusy || _saving || widget.onAvatarChanged == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final s = CampusStrings.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('profilePhoto'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ListTile(
                key: const ValueKey('take-profile-photo'),
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(s.t('takePhoto')),
                enabled: widget.avatarPicker != null,
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                key: const ValueKey('choose-profile-photo'),
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(s.t('chooseGallery')),
                enabled: widget.avatarPicker != null,
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
              if (_avatarUrl != null || _pendingPhoto != null)
                ListTile(
                  key: const ValueKey('remove-profile-photo'),
                  leading: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    s.t('removeProfilePhoto'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, 'remove'),
                ),
              if (_avatarDirty)
                ListTile(
                  key: const ValueKey('undo-profile-photo'),
                  leading: const Icon(Icons.undo),
                  title: Text(s.t('undoProfilePhoto')),
                  onTap: () => Navigator.pop(context, 'undo'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(s.t('cancel')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove' || action == 'undo') {
      setState(() {
        _pendingPhoto = null;
        _avatarDirty = action == 'remove' && _avatarUrl != null;
        _avatarError = null;
      });
      _onEdit();
      return;
    }
    setState(() {
      _photoBusy = true;
      _avatarError = null;
    });
    try {
      final photo = await widget.avatarPicker!.pick(
        source: action == 'camera'
            ? StudentAvatarSource.camera
            : StudentAvatarSource.gallery,
      );
      if (!mounted || photo == null) return;
      setState(() {
        _pendingPhoto = photo;
        _avatarDirty = true;
      });
      _onEdit();
    } catch (error) {
      if (mounted)
        setState(
          () => _avatarError = error is StudentAvatarProblem
              ? error.messageKey
              : 'avatarPickError',
        );
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _reviewPhoto() {
    final photo = _pendingPhoto;
    if (photo == null) return;
    final s = CampusStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.t('profilePhoto'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: (MediaQuery.sizeOf(context).height * .4).clamp(
                  140.0,
                  280.0,
                ),
                width: double.infinity,
                child: InteractiveViewer(
                  child: Image.memory(photo.bytes, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(s.t('close')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopScope(
      canPop: _allowPop || (!_saving && !_photoBusy && !_dirty),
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
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              GestureDetector(
                                key: const ValueKey('review-profile-photo'),
                                onTap: _pendingPhoto == null
                                    ? null
                                    : _reviewPhoto,
                                child: StudentProfileAvatar(
                                  key: const ValueKey('edit-profile-avatar'),
                                  name: _name.text,
                                  url: _avatarDirty && _pendingPhoto == null
                                      ? null
                                      : _avatarUrl,
                                  previewBytes: _pendingPhoto?.bytes,
                                  radius: 36,
                                ),
                              ),
                              if (_photoBusy)
                                const SizedBox(
                                  width: 78,
                                  height: 78,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (widget.onAvatarChanged != null) ...[
                          Center(
                            child: TextButton.icon(
                              key: const ValueKey('change-profile-photo'),
                              onPressed: _saving || _photoBusy
                                  ? null
                                  : _photoActions,
                              icon: const Icon(
                                Icons.add_a_photo_outlined,
                                size: 18,
                              ),
                              label: Text(
                                s.t(
                                  _photoBusy
                                      ? 'preparingProfilePhoto'
                                      : 'changeProfilePhoto',
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (_avatarError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                s.t(_avatarError!),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: scheme.error),
                              ),
                            ),
                          ),
                        const SizedBox(height: 20),
                        Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                key: const ValueKey('profile-name-input'),
                                controller: _name,
                                enabled: !_saving && !_photoBusy,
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
                                enabled: !_saving && !_photoBusy,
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
                                enabled: !_saving && !_photoBusy,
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
                          onPressed: _saving || _photoBusy ? null : _save,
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
