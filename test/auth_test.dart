import 'package:directo/data/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no config = not configured, demo-safe', () async {
    const config = FirebaseConfig(
      apiKey: '', appId: '', messagingSenderId: '', projectId: '');
    expect(config.isConfigured, isFalse);
    final auth = AuthService(config: config);
    expect(auth.isSignedIn, isFalse);
    expect(await auth.idToken(), isNull);
    expect(await auth.authStateChanges().first, isNull);
  });

  test('full dart-define config detected', () {
    const config = FirebaseConfig(
      apiKey: 'k', appId: 'a', messagingSenderId: 's', projectId: 'p');
    expect(config.isConfigured, isTrue);
    expect(config.options.projectId, 'p');
  });

  test('french auth errors', () {
    expect(frenchAuthError('wrong-password'),
        'E-mail ou mot de passe incorrect.');
    expect(frenchAuthError('network-request-failed'),
        contains('Wi-Fi'));
  });
}
