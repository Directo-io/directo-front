import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';

/// Printer backend integration point.
abstract class PrinterRepository {
  // INTEGRATION POINT
  Stream<List<Printer>> watchPrinters();
  Future<Printer> getPrinter(String printerId);
  Future<void> assignPrinter(String brandId, String station, String printerId);
  Future<void> printTicket(Order order, Printer printer, {int copies = 1});
  Future<void> testPrint(Printer printer);
  Stream<PrinterStatus> watchPrinterStatus(String printerId);
}
