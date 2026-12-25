import 'dart:async';
import 'dart:io';

import 'printer_socket_stub.dart';

export 'printer_socket_stub.dart' show PrinterSocketException;

Future<void> sendPrinterBytes(String host, int port, List<int> bytes) async {
  Socket? socket;
  try {
    socket = await Socket.connect(host, port,
        timeout: const Duration(seconds: 5));
    socket.add(bytes);
    await socket.flush().timeout(const Duration(seconds: 5));
  } on SocketException {
    throw const PrinterSocketException('unreachable');
  } on TimeoutException {
    throw const PrinterSocketException('timeout');
  } finally {
    await socket?.close();
  }
}

Future<bool> probePrinter(String host, int port, Duration timeout) async {
  Socket? socket;
  try {
    socket = await Socket.connect(host, port, timeout: timeout);
    return true;
  } catch (_) {
    return false;
  } finally {
    await socket?.close();
  }
}

Future<List<String>> localIpv4Addresses() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    return [
      for (final iface in interfaces)
        for (final addr in iface.addresses) addr.address,
    ];
  } catch (_) {
    throw const PrinterSocketException('noNetwork');
  }
}
