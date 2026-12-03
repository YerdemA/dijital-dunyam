import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum AuthMode { signIn, signUp }

/// Sign in or create an account (email + password). Closes on success.
class AuthPage extends ConsumerStatefulWidget {
  const new({super.key, this.initialMode = AuthMode.signIn});

  final AuthMode initialMode;

  static const ValueKey<String> emailKey = ValueKey('auth.email');
  static const ValueKey<String> passwordKey = ValueKey('auth.password');
  static const ValueKey<String> submitKey = ValueKey('auth.submit');
  static const ValueKey<String> modeKey = ValueKey('auth.mode');

  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static bool isEmail(String value) => _email.hasMatch(value.trim());

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late AuthMode _mode = widget.initialMode;
  bool _obscure = true;
  bool _busy = false;
  AuthFailure? _failure;

  bool get _signUp => _mode == AuthMode.signUp;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _failureText(AuthFailure failure) {
    final l10n = context.l10n;
    return switch (failure) {
      AuthFailure.invalidCredentials => l10n.authErrorInvalidCredentials,
      AuthFailure.emailInUse => l10n.authErrorEmailInUse,
      AuthFailure.invalidEmail => l10n.authEmailInvalid,
      AuthFailure.weakPassword => l10n.authPasswordWeak,
      AuthFailure.rateLimited => l10n.authErrorRateLimited,
      AuthFailure.network => l10n.authErrorNetwork,
      AuthFailure.unknown => l10n.authErrorUnknown,
    };
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final repository = ref.read(authRepositoryProvider);
    if (repository == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final email = _email.text.trim();
      final password = _password.text;
      if (_signUp) {
        await repository.signUp(email: email, password: password);
      } else {
        await repository.signIn(email: email, password: password);
      }
      TextInput.finishAutofillContext();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_signUp ? l10n.authSignedUp : l10n.authSignedIn),
        ),
      );
      router.pop();
    } on AuthException catch (e) {
      debugPrint('Auth failed: $e');
      if (mounted) setState(() => _failure = e.failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = _signUp ? l10n.authSignUpTitle : l10n.authSignInTitle;
    final failure = _failure;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
                      Text(
                        l10n.authIntro,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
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
                      TextFormField(
                        key: AuthPage.emailKey,
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          labelText: l10n.authEmailLabel,
                          prefixIcon: const Icon(Icons.mail_outline),
                        ),
                        validator: (value) => AuthPage.isEmail(value ?? '')
                            ? null
                            : l10n.authEmailInvalid,
                      ),
                      TextFormField(
                        key: AuthPage.passwordKey,
                        controller: _password,
                        enabled: !_busy,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: [
                          if (_signUp)
                            AutofillHints.newPassword
                          else
                            AutofillHints.password,
                        ],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: l10n.authPasswordLabel,
                          helperText: _signUp ? l10n.authPasswordHelper : null,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscure
                                ? l10n.authShowPassword
                                : l10n.authHidePassword,
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (value) {
                          final password = value ?? '';
                          if (_signUp) {
                            return PasswordRule.isValid(password)
                                ? null
                                : l10n.authPasswordWeak;
                          }
                          return password.isEmpty
                              ? l10n.authPasswordEmpty
                              : null;
                        },
                      ),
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
                        child: Text(title),
                      ),
                      if (_busy) const LinearProgressIndicator(),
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
