import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/platform/window_setup.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/auth/presentation/foreign_data_dialog.dart';
import 'package:dijital_dunyam/features/auth/presentation/google_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum AuthMode { signIn, signUp }

/// Where the page is: the email + password form, or an emailed-code step.
enum _Step { form, verify, forgot, reset }

/// Sign in or create an account (email + password). Closes on success.
class AuthPage extends ConsumerStatefulWidget {
  const new({super.key, this.initialMode = AuthMode.signIn});

  final AuthMode initialMode;

  static const ValueKey<String> emailKey = ValueKey('auth.email');
  static const ValueKey<String> passwordKey = ValueKey('auth.password');
  static const ValueKey<String> submitKey = ValueKey('auth.submit');
  static const ValueKey<String> privacyKey = ValueKey('auth.privacy');
  static const ValueKey<String> modeKey = ValueKey('auth.mode');
  static const ValueKey<String> codeKey = ValueKey('auth.code');
  static const ValueKey<String> newPasswordKey = ValueKey('auth.newPassword');
  static const ValueKey<String> forgotKey = ValueKey('auth.forgot');
  static const ValueKey<String> resendKey = ValueKey('auth.resend');
  static const ValueKey<String> backKey = ValueKey('auth.back');
  static const ValueKey<String> googleKey = ValueKey('auth.google');
  static const ValueKey<String> cancelGoogleKey = ValueKey('auth.cancelGoogle');

  static final RegExp _code = RegExp(r'^\d{6,10}$');

  static bool isCode(String value) => _code.hasMatch(value.trim());

  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static bool isEmail(String value) => _email.hasMatch(value.trim());

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  late AuthMode _mode = widget.initialMode;
  _Step _step = _Step.form;
  bool _obscure = true;
  bool _busy = false;

  /// A browser Google sign-in is waiting (desktop).
  bool _inBrowser = false;
  AuthFailure? _failure;

  bool get _signUp => _mode == AuthMode.signUp;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  String _failureText(AuthFailure failure) {
    final l10n = context.l10n;
    return switch (failure) {
      AuthFailure.invalidCredentials => l10n.authErrorInvalidCredentials,
      AuthFailure.emailInUse => l10n.authErrorEmailInUse,
      AuthFailure.invalidEmail => l10n.authEmailInvalid,
      AuthFailure.weakPassword => l10n.authPasswordWeak,
      AuthFailure.invalidCode => l10n.authErrorInvalidCode,
      AuthFailure.emailNotConfirmed => l10n.authErrorEmailNotConfirmed,
      AuthFailure.samePassword => l10n.authErrorSamePassword,
      AuthFailure.rateLimited => l10n.authErrorRateLimited,
      AuthFailure.network => l10n.authErrorNetwork,
      // Not shown (see _busyRun).
      AuthFailure.cancelled => l10n.authErrorUnknown,
      AuthFailure.unknown => l10n.authErrorUnknown,
    };
  }

  /// Runs [action] with the busy state and the error line.
  Future<void> _busyRun(
    Future<void> Function(AuthRepository repo) action,
  ) async {
    final repository = ref.read(authRepositoryProvider);
    if (_busy || repository == null) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await action(repository);
    } on AuthException catch (e) {
      debugPrint('Auth failed: $e');
      // Backing out of Google is not an error.
      if (mounted && e.failure != AuthFailure.cancelled) {
        setState(() => _failure = e.failure);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _go(_Step step) => setState(() {
    _step = step;
    _failure = null;
    _code.clear();
    _newPassword.clear();
  });

  String get _emailText => _email.text.trim();

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final l10n = context.l10n;
    await _busyRun((repository) async {
      final email = _emailText;
      final password = _password.text;
      switch (_step) {
        case _Step.form when _signUp:
          final user = await repository.signUp(
            email: email,
            password: password,
          );
          if (user == null) {
            _go(_Step.verify);
          } else {
            await _done(l10n.authSignedUp);
          }
        case _Step.form:
          try {
            await repository.signIn(email: email, password: password);
          } on AuthException catch (e) {
            if (e.failure != AuthFailure.emailNotConfirmed) rethrow;
            // Signed up but never entered the code: send a fresh one.
            await repository.resendSignUpCode(email);
            _go(_Step.verify);
            return;
          }
          await _done(l10n.authSignedIn);
        case _Step.verify:
          await repository.verifySignUp(email: email, code: _code.text);
          await _done(l10n.authSignedUp);
        case _Step.forgot:
          await repository.sendPasswordReset(email);
          _go(_Step.reset);
        case _Step.reset:
          await repository.resetPassword(
            email: email,
            code: _code.text,
            newPassword: _newPassword.text,
          );
          await _done(l10n.authPasswordChanged);
      }
    });
  }

  Future<void> _resend() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    await _busyRun((repository) async {
      await repository.resendSignUpCode(_emailText);
      messenger.showSnackBar(SnackBar(content: Text(l10n.authCodeResent)));
    });
  }

  Future<void> _google() async {
    final l10n = context.l10n;
    var signedIn = false;
    setState(() => _inBrowser = AppPlatform.supportsBrowserSignIn);
    await _busyRun((repository) async {
      await repository.signInWithGoogle();
      signedIn = true;
    });
    if (!mounted) return;
    setState(() => _inBrowser = false);
    if (!signedIn) return;
    bringWindowToFront();
    await _done(l10n.authSignedIn);
  }

  /// Signed in: say so, settle another account's rows, close.
  Future<void> _done(String message) async {
    final repository = ref.read(authRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    TextInput.finishAutofillContext();
    messenger.showSnackBar(SnackBar(content: Text(message)));
    // Another account's rows on this device: the user decides.
    final userId = repository?.currentUser?.id;
    if (userId != null && mounted) {
      await resolveForeignData(context, ref, userId);
    }
    router.pop();
  }

  String get _title {
    final l10n = context.l10n;
    return switch (_step) {
      _Step.form => _signUp ? l10n.authSignUpTitle : l10n.authSignInTitle,
      _Step.verify => l10n.authVerifyTitle,
      _Step.forgot || _Step.reset => l10n.authResetTitle,
    };
  }

  String get _action {
    final l10n = context.l10n;
    return switch (_step) {
      _Step.form => _title,
      _Step.verify => l10n.authVerifyAction,
      _Step.forgot => l10n.authSendCode,
      _Step.reset => l10n.authResetAction,
    };
  }

  Widget _hint(String text) => Text(
    text,
    style: context.textTheme.bodyMedium?.copyWith(
      color: context.colorScheme.onSurfaceVariant,
    ),
  );

  Widget _emailField() {
    final l10n = context.l10n;
    return TextFormField(
      key: AuthPage.emailKey,
      controller: _email,
      enabled: !_busy,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.email],
      onFieldSubmitted: _step == _Step.forgot ? (_) => _submit() : null,
      decoration: InputDecoration(
        labelText: l10n.authEmailLabel,
        prefixIcon: const Icon(Icons.mail_outline),
      ),
      validator: (value) =>
          AuthPage.isEmail(value ?? '') ? null : l10n.authEmailInvalid,
    );
  }

  Widget _passwordField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required bool isNew,
  }) {
    final l10n = context.l10n;
    return TextFormField(
      key: key,
      controller: controller,
      enabled: !_busy,
      obscureText: _obscure,
      textInputAction: TextInputAction.done,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: [
        if (isNew) AutofillHints.newPassword else AutofillHints.password,
      ],
      onFieldSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: label,
        helperText: isNew ? l10n.authPasswordHelper : null,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _obscure ? l10n.authShowPassword : l10n.authHidePassword,
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
      validator: (value) {
        final password = value ?? '';
        if (isNew) {
          return PasswordRule.isValid(password) ? null : l10n.authPasswordWeak;
        }
        return password.isEmpty ? l10n.authPasswordEmpty : null;
      },
    );
  }

  Widget _codeField() {
    final l10n = context.l10n;
    return TextFormField(
      key: AuthPage.codeKey,
      controller: _code,
      enabled: !_busy,
      autofocus: true,
      keyboardType: TextInputType.number,
      textInputAction: _step == _Step.reset
          ? TextInputAction.next
          : TextInputAction.done,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      onFieldSubmitted: _step == _Step.verify ? (_) => _submit() : null,
      decoration: InputDecoration(
        labelText: l10n.authCodeLabel,
        prefixIcon: const Icon(Icons.pin_outlined),
      ),
      validator: (value) =>
          AuthPage.isCode(value ?? '') ? null : l10n.authCodeInvalid,
    );
  }

  List<Widget> _fields() {
    final l10n = context.l10n;
    final email = _emailText;
    return switch (_step) {
      _Step.form => [
        _hint(l10n.authIntro),
        if (ref.read(authRepositoryProvider)?.supportsGoogle ?? false) ...[
          OutlinedButton.icon(
            key: AuthPage.googleKey,
            onPressed: _busy ? null : _google,
            icon: const GoogleLogo(),
            label: Text(l10n.authGoogle),
          ),
          if (_inBrowser)
            Row(
              children: [
                Expanded(child: _hint(l10n.authGoogleInBrowser)),
                TextButton(
                  key: AuthPage.cancelGoogleKey,
                  onPressed: () => unawaited(
                    ref.read(authRepositoryProvider)?.cancelGoogleSignIn(),
                  ),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          Row(
            spacing: AppSpacing.md,
            children: [
              const Expanded(child: Divider()),
              Text(l10n.authOr, style: context.textTheme.labelMedium),
              const Expanded(child: Divider()),
            ],
          ),
        ],
        SegmentedButton<AuthMode>(
          key: AuthPage.modeKey,
          segments: [
            ButtonSegment(
              value: AuthMode.signIn,
              label: Text(l10n.authSignInTitle),
            ),
            ButtonSegment(
              value: AuthMode.signUp,
              label: Text(l10n.authSignUpTitle),
            ),
          ],
          selected: {_mode},
          showSelectedIcon: false,
          onSelectionChanged: _busy
              ? null
              : (selection) => setState(() {
                  _mode = selection.single;
                  _failure = null;
                }),
        ),
        _emailField(),
        _passwordField(
          key: AuthPage.passwordKey,
          controller: _password,
          label: l10n.authPasswordLabel,
          isNew: _signUp,
        ),
      ],
      _Step.verify => [_hint(l10n.authVerifyBody(email)), _codeField()],
      _Step.forgot => [_hint(l10n.authResetIntro), _emailField()],
      _Step.reset => [
        _hint(l10n.authResetBody(email)),
        _codeField(),
        _passwordField(
          key: AuthPage.newPasswordKey,
          controller: _newPassword,
          label: l10n.authNewPasswordLabel,
          isNew: true,
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failure = _failure;
    final onForm = _step == _Step.form;

    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.readableMaxWidth,
              ),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.lg,
                    children: [
                      ..._fields(),
                      AnimatedSwitcher(
                        duration: AppMotion.normal,
                        child: failure == null
                            ? const SizedBox.shrink()
                            : Text(
                                _failureText(failure),
                                key: ValueKey(failure),
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: context.colorScheme.error,
                                ),
                              ),
                      ),
                      FilledButton(
                        key: AuthPage.submitKey,
                        onPressed: _busy ? null : _submit,
                        child: Text(_action),
                      ),
                      if (_busy) const LinearProgressIndicator(),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          if (onForm && !_signUp)
                            TextButton(
                              key: AuthPage.forgotKey,
                              onPressed: _busy ? null : () => _go(_Step.forgot),
                              child: Text(l10n.authForgotPassword),
                            ),
                          if (_step == _Step.verify)
                            TextButton(
                              key: AuthPage.resendKey,
                              onPressed: _busy ? null : _resend,
                              child: Text(l10n.authResendCode),
                            ),
                          if (!onForm)
                            TextButton(
                              key: AuthPage.backKey,
                              onPressed: _busy ? null : () => _go(_Step.form),
                              child: Text(l10n.authChangeEmail),
                            ),
                        ],
                      ),
                      if (onForm && _signUp) ...[
                        Text(
                          l10n.authConsent,
                          style: context.textTheme.bodySmall,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            key: AuthPage.privacyKey,
                            onPressed: () => context.push(AppRoutes.privacy),
                            child: Text(l10n.authReadPrivacy),
                          ),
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
