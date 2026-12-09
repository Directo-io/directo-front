import 'package:equatable/equatable.dart';

enum UserRole { staff, owner }

class User extends Equatable {
  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.restaurantId,
    this.pinLockEnabled = false,
  });

  final String id;
  final String email;
  final String name;
  final UserRole role;
  final String restaurantId;
  final bool pinLockEnabled;

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      role: UserRole.values.firstWhere(
        (e) => e.name == json['role'],
        orElse: () => UserRole.staff,
      ),
      restaurantId: json['restaurant_id'] as String,
      pinLockEnabled: json['pin_lock_enabled'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'role': role.name,
      'restaurant_id': restaurantId,
      'pin_lock_enabled': pinLockEnabled,
    };
  }

  @override
  List<Object?> get props => [id, email, name, role, restaurantId, pinLockEnabled];
}
