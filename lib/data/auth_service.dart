/// Firebase Auth for the Directo tablet.
///
/// Configuration defaults mirror the registered Android app
/// (com.directo.directo, project platto-11fee) in
/// `android/app/google-services.json`; `--dart-define` values
/// override per environment. Client config only — no secrets,
/// and no manual-token fallback.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Firebase project config passed at build/run time.
///
/// Example:
///   flutter run \
///     --dart-define=FIREBASE_API_KEY=... \
///     --dart-define=FIREBASE_APP_ID=1:...:android:... \
///     --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
///     --dart-define=FIREBASE_PROJECT_ID=...
class FirebaseConfig {
  const FirebaseConfig({
    this.apiKey = const String.fromEnvironment('FIREBASE_API_KEY',
        defaultValue: 'AIzaSyBZ-uGjarMBzWN5YOVkUI6hVOXKfye6wDk'),
    this.appId = const String.fromEnvironment('FIREBASE_APP_ID',
        defaultValue: '1:471845125693:android:75bbefc6d6055e9d82b454'),
    // Android registration ACTIVE (Astra, 2026-12-26): project
    // platto-11fee, package com.directo.directo. Defaults below
    // mirror android/app/google-services.json (client config,
    // not secrets); dart-define overrides per environment.
    this.messagingSenderId = const String.fromEnvironment(
        'FIREBASE_MESSAGING_SENDER_ID',
        defaultValue: '471845125693'),
    this.projectId = const String.fromEnvironment('FIREBASE_PROJECT_ID',
        defaultValue: 'platto-11fee'),
    this.authDomain = const String.fromEnvironment('FIREBASE_AUTH_DOMAIN',
        defaultValue: 'platto-11fee.firebaseapp.com'),
    this.storageBucket = const String.fromEnvironment('FIREBASE_STORAGE_BUCKET',
        defaultValue: 'platto-11fee.firebasestorage.app'),
  });

  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String authDomain;
  final String storageBucket;

  /// True when the four required values were provided.
  bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  FirebaseOptions get options => FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        authDomain: authDomain.isEmpty ? null : authDomain,
        storageBucket: storageBucket.isEmpty ? null : storageBucket,
      );
}

/// Thin wrapper over FirebaseAuth, safe to call before/without a
/// successful Firebase init: every method degrades to
/// signed-out / null instead of throwing, so demo mode keeps
/// working with zero config.
class AuthService {
  AuthService({FirebaseConfig config = const FirebaseConfig()})
      : _config = config;

  final FirebaseConfig _config;
  bool _ready = false;

  /// True after a successful Firebase.initializeApp.
  bool get isReady => _ready;

  /// True when dart-define config was supplied at build time.
  bool get isConfigured => _config.isConfigured;

  /// Initialise Firebase. With dart-define config, uses it
  /// explicitly; otherwise tries the platform default
  /// (google-services.json on Android). Returns [isReady].
  /// Never throws: missing config = demo mode.
  Future<bool> init() async {
    if (_ready) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: _config.isConfigured ? _config.options : null,
        );
      }
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  FirebaseAuth? get _auth => _ready ? FirebaseAuth.instance : null;

  User? get currentUser => _auth?.currentUser;

  bool get isSignedIn => currentUser != null;

  String? get email => currentUser?.email;

  /// Auth state stream; a single null when Firebase is absent.
  Stream<User?> authStateChanges() =>
      _auth?.authStateChanges() ?? Stream<User?>.value(null);

  /// Email/password sign-in. Throws [AuthException] with a
  /// French, kitchen-safe message on failure.
  Future<User> signIn(String email, String password) async {
    await init(); // retry: transient init failure must not brick login
    final auth = _auth;
    if (auth == null) {
      throw AuthException(
        'Connexion indisponible sur cette tablette. Utilisez le mode démo en attendant.',
      );
    }
    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw AuthException('Connexion échouée. Réessayez.');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(frenchAuthError(e.code));
    }
  }

  Future<void> sendPasswordReset(String email) async {
    await init();
    final auth = _auth;
    if (auth == null) throw AuthException('Connexion indisponible sur cette tablette.');
    try { await auth.sendPasswordResetEmail(email: email.trim()); }
    on FirebaseAuthException catch (e) { throw AuthException(frenchAuthError(e.code)); }
  }

  Future<void> signOut() async {
    try {
      await _auth?.signOut();
    } catch (_) {
      // Sign-out is best-effort; the gate re-checks state anyway.
    }
  }

  /// Fresh Firebase ID token for `Authorization: Bearer …`.
  /// Firebase caches and auto-refreshes; [forceRefresh] after a
  /// 401. Null when signed out / unconfigured.
  Future<String?> idToken({bool forceRefresh = false}) async {
    final user = currentUser;
    if (user == null) return null;
    try {
      return await user.getIdToken(forceRefresh);
    } catch (_) {
      return null;
    }
  }
}

/// Sign-in failure with a French message safe to show staff.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// FirebaseAuth error code -> French staff-facing message.
String frenchAuthError(String code) => switch (code) {
      'invalid-email' => 'Adresse e-mail invalide.',
      'user-disabled' => 'Ce compte est désactivé. Contactez Directo.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'E-mail ou mot de passe incorrect.',
      'too-many-requests' => 'Trop de tentatives. Patientez quelques minutes.',
      'network-request-failed' =>
        'Pas de connexion internet. Vérifiez le Wi-Fi.',
      'operation-not-allowed' =>
        'Connexion par e-mail non activée. Contactez Directo.',
      _ => 'Connexion échouée. Réessayez.',
    };
