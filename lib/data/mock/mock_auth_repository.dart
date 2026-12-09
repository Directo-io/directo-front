import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/user.dart';
import 'package:directo/domain/repositories/auth_repository.dart';

/// Mock authentication repository. Simulated latency 200–600ms, no network.
class MockAuthRepository extends AuthRepository {
  MockAuthRepository();

  final _user = MockData.mockUser;
  final _controller = StreamController<User?>.broadcast();

  @override
  bool get isAuthenticated => true;

  @override
  Stream<User?> watchUser() => _controller.stream;

  @override
  Future<User> login(String email, String password) async {
    await _latency();
    if (email == MockData.mockUser.email && password == MockData.mockPassword) {
      _controller.add(_user);
      return _user;
    }
    throw AuthException('Identifiant ou mot de passe incorrect.');
  }

  @override
  Future<void> logout() async {
    await _latency();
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
