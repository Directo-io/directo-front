import 'package:directo/domain/models/user.dart';

/// Authentication backend integration point. The real backend plugs in here.
abstract class AuthRepository {
  // INTEGRATION POINT
  Future<User> login(String email, String password);
  Future<void> logout();
  Stream<User?> watchUser();
  bool get isAuthenticated;
}
