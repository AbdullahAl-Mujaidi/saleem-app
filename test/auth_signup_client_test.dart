import 'package:flutter_test/flutter_test.dart';

import 'package:saleem_app/features/authentication/data/repositories/auth_repository_impl.dart';

void main() {
  test('provisioning uses an isolated Firebase app and safe reset link', () {
    expect(AuthRepositoryImpl.provisioningAppName, 'saleem-provisioning');
    expect(
      AuthRepositoryImpl.resetPath,
      'saleem://auth-callback/reset-password',
    );
  });

  test('demo identifiers never contain passwords', () {
    expect(AuthRepositoryImpl.demoEmails, isNotEmpty);
    for (final entry in AuthRepositoryImpl.demoEmails.entries) {
      expect(entry.value, contains('@'));
      expect(entry.value.toLowerCase(), isNot(entry.key.toLowerCase()));
    }
  });
}
