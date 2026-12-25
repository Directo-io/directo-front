/// Transport-level printer socket failure (platform independent).
class PrinterSocketException implements Exception {
  const PrinterSocketException(this.kind);
  final String kind; // 'unreachable' | 'timeout' | 'noNetwork'
}

Future<void> sendPrinterBytes(
    String host, int port, List<int> bytes) async {
  throw const PrinterSocketException('unreachable');
}

Future<bool> probePrinter(String host, int port, Duration timeout) async =>
    false;

Future<List<String>> localIpv4Addresses() async {
  throw const PrinterSocketException('noNetwork');
}
