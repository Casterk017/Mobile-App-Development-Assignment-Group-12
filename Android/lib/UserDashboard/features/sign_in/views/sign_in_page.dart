import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';

/// UI only. Successful authentication and session management belong to the host.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key, this.onSignIn, this.onPreview});
  final Future<void> Function(String identifier, String password)? onSignIn;
  final VoidCallback? onPreview;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.onSignIn == null) {
      setState(() => _errorKey = 'authNotConnected');
      return;
    }
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await widget.onSignIn!(_identifier.text.trim(), _password.text);
      if (mounted) _password.clear();
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'signInFailed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(28, 48, 28, 52),
                      color: CampusColors.primary,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 34,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'CampusSafe',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.t('campusTagline'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -20),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.t('loginWelcome'),
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.t('loginCaption'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 28),
                            AutofillGroup(
                              child: Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.t('loginIdentifier'),
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 8),
                                        Semantics(
                                          label: s.t('loginIdentifier'),
                                          child: TextFormField(
                                            key: const ValueKey(
                                              'login-identifier',
                                            ),
                                            controller: _identifier,
                                            enabled: !_busy,
                                            autofillHints: const [
                                              AutofillHints.username,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            autocorrect: false,
                                            maxLength: 254,
                                            decoration: InputDecoration(
                                              hintText: s.t('identifierHint'),
                                              prefixIcon: const Icon(
                                                Icons.mail_outline,
                                              ),
                                              counterText: '',
                                            ),
                                            validator: (value) =>
                                                value == null ||
                                                    value.trim().isEmpty
                                                ? s.t('identifierRequired')
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.t('password'),
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 8),
                                        Semantics(
                                          label: s.t('password'),
                                          child: TextFormField(
                                            key: const ValueKey(
                                              'login-password',
                                            ),
                                            controller: _password,
                                            enabled: !_busy,
                                            autofillHints: const [
                                              AutofillHints.password,
                                            ],
                                            obscureText: _obscure,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) => _submit(),
                                            decoration: InputDecoration(
                                              hintText: s.t('passwordHint'),
                                              prefixIcon: const Icon(
                                                Icons.lock_outline,
                                              ),
                                              suffixIcon: IconButton(
                                                tooltip: s.t(
                                                  _obscure
                                                      ? 'showPassword'
                                                      : 'hidePassword',
                                                ),
                                                onPressed: _busy
                                                    ? null
                                                    : () => setState(
                                                        () => _obscure =
                                                            !_obscure,
                                                      ),
                                                icon: Icon(
                                                  _obscure
                                                      ? Icons
                                                            .visibility_outlined
                                                      : Icons
                                                            .visibility_off_outlined,
                                                ),
                                              ),
                                            ),
                                            validator: (value) =>
                                                value == null || value.isEmpty
                                                ? s.t('passwordRequired')
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (_errorKey != null) ...[
                                      const SizedBox(height: 16),
                                      Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          s.t(_errorKey!),
                                          key: const ValueKey('login-error'),
                                          style: TextStyle(
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 24),
                                    FilledButton(
                                      key: const ValueKey('login-submit'),
                                      onPressed: _busy ? null : _submit,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        child: Text(
                                          s.t(_busy ? 'signingIn' : 'signIn'),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (widget.onPreview != null) ...[
                              const SizedBox(height: 24),
                              TextButton(
                                key: const ValueKey('preview-dashboard'),
                                onPressed: _busy
                                    ? null
                                    : () {
                                        _password.clear();
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        widget.onPreview!();
                                      },
                                child: Text(
                                  s.t('previewDashboard'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.t('previewDescription'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
