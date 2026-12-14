import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/user.dart';
import 'package:directo/domain/repositories/auth_repository.dart';

/// Mock authentication repository. Simulated latency 200–600ms, no network.
class MockAuthRepository extends AuthRepository {
  MockAuthRepository();

  User? _current;
  final _controller = StreamController<User?>.broadcast();

  @override
  bool get isAuthenticated => _current != null;

  /// Emits the current user (null when signed out), then every sign-in/out.
  @override
  Stream<User?> watchUser() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<User> login(String email, String password) async {
    await _latency();
    if (email == MockData.mockUser.email && password == MockData.mockPassword) {
      _current = MockData.mockUser;
      _controller.add(_current);
      return _current!;
    }
    throw AuthException('Identifiant ou mot de passe incorrect.');
  }

  @override
  Future<void> logout() async {
    await _latency();
    _current = null;
    _controller.add(null);
  }

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 400));
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}
