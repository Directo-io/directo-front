/// Transport-level printer socket failure (platform independent).
class PrinterSocketException implements Exception {
  PrinterSocketException(this.kind);
  final String kind; // 'unreachable' | 'timeout' | 'noNetwork'
}

Future<void> sendPrinterBytes(String host, int port, List<int> bytes) async {
  throw PrinterSocketException('unreachable');
}

Future<bool> probePrinter(String host, int port, Duration timeout) async =>
    false;

Future<List<String>> localIpv4Addresses() async {
  throw PrinterSocketException('noNetwork');
}
