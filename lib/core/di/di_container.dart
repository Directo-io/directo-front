import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:directo/data/mock/mock_auth_repository.dart';
import 'package:directo/data/mock/mock_brand_repository.dart';
import 'package:directo/data/mock/mock_menu_repository.dart';
import 'package:directo/data/mock/mock_order_repository.dart';
import 'package:directo/data/mock/mock_printer_repository.dart';
import 'package:directo/domain/repositories/auth_repository.dart';
import 'package:directo/domain/repositories/brand_repository.dart';
import 'package:directo/domain/repositories/menu_repository.dart';
import 'package:directo/domain/repositories/order_repository.dart';
import 'package:directo/domain/repositories/printer_repository.dart';

/// DI container: Riverpod providers for all repositories.
/// Repositories are injected as abstract Dart interfaces with mock implementations.
/// INTEGRATION POINT — swap a `MockXRepository` for the real backend here.
final authRepositoryProvider = Provider<AuthRepository>((ref) => MockAuthRepository());
final orderRepositoryProvider = Provider<OrderRepository>((ref) => MockOrderRepository());
final brandRepositoryProvider = Provider<BrandRepository>((ref) => MockBrandRepository());
final menuRepositoryProvider = Provider<MenuRepository>((ref) => MockMenuRepository());
final printerRepositoryProvider = Provider<PrinterRepository>((ref) => MockPrinterRepository());
