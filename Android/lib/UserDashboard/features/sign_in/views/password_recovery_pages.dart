import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/student_recovery.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, required this.send});
  final Future<void> Function(String email) send;
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false, _sent = false, _failed = false;
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.send(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(s.t('forgotPassword'))),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _sent ? Icons.mail_outline : Icons.lock_outline,
                            size: 32,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        s.t(_sent ? 'designCheckInbox' : 'resetPassword'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(s.t(_sent ? 'resetEmailSent' : 'resetEmailIntro')),
                      const SizedBox(height: 20),
                      if (!_sent)
                        TextFormField(
                          key: const ValueKey('recovery-email'),
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: InputDecoration(labelText: s.t('email')),
                          validator: (value) =>
                              RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value?.trim() ?? '')
                              ? null
                              : s.t('recoveryEmailInvalid'),
                        ),
                      if (_failed)
                        Text(
                          s.t('recoveryRequestFailed'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      const SizedBox(height: 16),
                      if (!_sent)
                        FilledButton(
                          key: const ValueKey('send-recovery-email'),
                          onPressed: _busy ? null : _send,
                          child: Text(s.t(_busy ? 'saving' : 'sendResetEmail')),
                        )
                      else
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(s.t('backToLogin')),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.controller});
  final StudentRecoveryController controller;
  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController(), _confirm = TextEditingController();
  bool _hidden = true;
  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await widget.controller.update(_password.text);
      if (mounted) {
        _password.clear();
        _confirm.clear();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final c = widget.controller;
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(s.t('resetPassword')),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (c.completed) ...[
                        Icon(
                          Icons.check_circle_outline,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          s.t('passwordResetDone'),
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          key: const ValueKey('recovery-back-login'),
                          onPressed: c.dismiss,
                          child: Text(s.t('backToLogin')),
                        ),
                      ] else ...[
                        Text(
                          s.t('designChoosePassword'),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          key: const ValueKey('recovery-new-password'),
                          controller: _password,
                          enabled: !c.busy,
                          obscureText: _hidden,
                          maxLength: 128,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            labelText: s.t('password'),
                            helperText: s.t('designPasswordMinimum'),
                            counterText: '',
                            suffixIcon: IconButton(
                              tooltip: s.t(
                                _hidden ? 'showPassword' : 'hidePassword',
                              ),
                              onPressed: () =>
                                  setState(() => _hidden = !_hidden),
                              icon: Icon(
                                _hidden
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) => (value?.length ?? 0) >= 8
                              ? null
                              : s.t('recoveryPasswordInvalid'),
                        ),
                        TextFormField(
                          key: const ValueKey('recovery-confirm-password'),
                          controller: _confirm,
                          enabled: !c.busy,
                          obscureText: _hidden,
                          maxLength: 128,
                          decoration: InputDecoration(
                            labelText: s.t('confirmNewPassword'),
                            counterText: '',
                          ),
                          validator: (value) => value == _password.text
                              ? null
                              : s.t('recoveryPasswordMismatch'),
                        ),
                        if (c.failed)
                          Text(
                            s.t('recoveryUpdateFailed'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        const SizedBox(height: 16),
                        FilledButton(
                          key: const ValueKey('save-recovery-password'),
                          onPressed: c.busy ? null : _save,
                          child: Text(s.t(c.busy ? 'saving' : 'resetPassword')),
                        ),
                        TextButton(
                          onPressed: c.busy
                              ? null
                              : () async {
                                  try {
                                    await c.cancel();
                                  } catch (_) {}
                                },
                          child: Text(s.t('cancel')),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
