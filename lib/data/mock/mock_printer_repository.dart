import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';
import 'package:directo/domain/repositories/printer_repository.dart';

/// Mock printer repository. Simulated latency 200–600ms, all in-memory.
class MockPrinterRepository extends PrinterRepository {
  MockPrinterRepository();

  final _printers = {for (final p in MockData.printers) p.id: p};
  final _statusControllers = <String, StreamController<PrinterStatus>>{};
  final _listController = StreamController<List<Printer>>.broadcast();

  /// Emits the current printers, then every assignment or status change.
  @override
  Stream<List<Printer>> watchPrinters() async* {
    yield _printers.values.toList();
    yield* _listController.stream;
  }

  @override
  Future<Printer> getPrinter(String printerId) async {
    await _latency();
    final p = _printers[printerId];
    if (p == null) throw Exception('Imprimante introuvable');
    return p;
  }

  @override
  Future<void> assignPrinter(String brandId, String station, String printerId) async {
    await _latency();
    final p = _printers[printerId];
    if (p == null) return;
    _printers[printerId] = p.copyWith(
      assignedBrandId: brandId,
      assignedStation: station == 'kitchen' ? PrinterStation.kitchen : PrinterStation.receipt,
    );
    _listController.add(_printers.values.toList());
  }

  @override
  Future<void> printTicket(Order order, Printer printer, {int copies = 1}) async {
    await _latency();
    if (printer.status == PrinterStatus.paperOut) {
      throw PrinterException('Papier manquant sur ${printer.name}.');
    }
    if (printer.status == PrinterStatus.offline) {
      throw PrinterException('Imprimante hors ligne : ${printer.name}.');
    }
  }

  @override
  Future<void> testPrint(Printer printer) async {
    await _latency();
    if (printer.status != PrinterStatus.online) {
      throw PrinterException('Imprimante indisponible : ${printer.name}.');
    }
  }

  @override
  Stream<PrinterStatus> watchPrinterStatus(String printerId) {
    return (_statusControllers[printerId] ??=
            StreamController<PrinterStatus>.broadcast())
        .stream;
  }

  void setStatus(String printerId, PrinterStatus status) {
    final p = _printers[printerId];
    if (p == null) return;
    _printers[printerId] = p.copyWith(status: status);
    _listController.add(_printers.values.toList());
    _statusControllers[printerId]?.add(status);
  }

  List<Printer> get printers => _printers.values.toList();

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 400));
}

class PrinterException implements Exception {
  final String message;
  PrinterException(this.message);
  @override
  String toString() => message;
}
