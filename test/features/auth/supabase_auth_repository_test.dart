import 'package:dijital_dunyam/features/auth/data/supabase_auth_repository.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart' as domain;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  domain.AuthFailure map(AuthException e) =>
      SupabaseAuthRepository.mapFailure(e);

  test('maps server error codes to user-facing failures', () {
    for (final (code, failure) in [
      ('otp_expired', domain.AuthFailure.invalidCode),
      ('email_not_confirmed', domain.AuthFailure.emailNotConfirmed),
      ('same_password', domain.AuthFailure.samePassword),
    ]) {
      expect(
        map(AuthApiException('x', statusCode: '400', code: code)),
        failure,
      );
    }
    expect(
      map(
        const AuthApiException(
          'x',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      ),
      domain.AuthFailure.invalidCredentials,
    );
    expect(
      map(
        const AuthApiException(
          'x',
          statusCode: '422',
          code: 'user_already_exists',
        ),
      ),
      domain.AuthFailure.emailInUse,
    );
    expect(
      map(const AuthApiException('x', statusCode: '422', code: 'email_exists')),
      domain.AuthFailure.emailInUse,
    );
    expect(
      map(
        const AuthApiException(
          'x',
          statusCode: '400',
          code: 'email_address_invalid',
        ),
      ),
      domain.AuthFailure.invalidEmail,
    );
    expect(
      map(
        const AuthApiException(
          'x',
          statusCode: '429',
          code: 'over_request_rate_limit',
        ),
      ),
      domain.AuthFailure.rateLimited,
    );
    expect(
      map(const AuthApiException('x', statusCode: '429')),
      domain.AuthFailure.rateLimited,
    );
    expect(
      map(
        const AuthApiException(
          'x',
          statusCode: '500',
          code: 'unexpected_failure',
        ),
      ),
      domain.AuthFailure.unknown,
    );
  });

  test('maps typed exceptions', () {
    expect(
      map(AuthRetryableFetchException(message: 'offline')),
      domain.AuthFailure.network,
    );
    expect(
      map(
        AuthWeakPasswordException(
          message: 'weak',
          statusCode: '422',
          reasons: ['length'],
        ),
      ),
      domain.AuthFailure.weakPassword,
    );
  });

  test('password rule mirrors the server', () {
    expect(domain.PasswordRule.isValid('abc12345'), isTrue);
    expect(domain.PasswordRule.isValid('abcdefgh'), isFalse);
    expect(domain.PasswordRule.isValid('12345678'), isFalse);
    expect(domain.PasswordRule.isValid('abc1234'), isFalse);
  });
}
