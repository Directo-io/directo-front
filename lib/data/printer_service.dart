import 'dart:async';
import 'printer_socket_stub.dart' if (dart.library.io) 'printer_socket_io.dart';

import 'package:flutter/services.dart';

import '../domain/order.dart';

/// How the kitchen printer is reached.
enum PrinterKind { none, wifi, bluetooth }

extension PrinterKindX on PrinterKind {
  String get storageValue => name;

  static PrinterKind fromStorage(String? raw) => switch (raw) {
        'wifi' => PrinterKind.wifi,
        'bluetooth' => PrinterKind.bluetooth,
        _ => PrinterKind.none,
      };
}

/// A printer found by autoscan (Wi-Fi probe or paired Bluetooth).
class DiscoveredPrinter {
  const DiscoveredPrinter({
    required this.kind,
    required this.name,
    this.ip = '',
    this.port = 9100,
    this.address = '',
  });

  final PrinterKind kind;

  /// Display label: Bluetooth device name, or IP for Wi-Fi.
  final String name;
  final String ip;
  final int port;

  /// Bluetooth MAC address.
  final String address;

  /// Secondary line shown under the name in Réglages.
  String get subtitle => kind == PrinterKind.bluetooth
      ? 'Bluetooth · $address'
      : 'Wi-Fi · $ip:$port';

  @override
  bool operator ==(Object other) =>
      other is DiscoveredPrinter &&
      other.kind == kind &&
      other.ip == ip &&
      other.port == port &&
      other.address == address;

  @override
  int get hashCode => Object.hash(kind, ip, port, address);
}

/// Hosts to probe on the /24 subnet of [localIp], excluding the
/// tablet itself, network (.0) and broadcast (.255). Common printer
/// addresses (.50, .100, .200…) come first so results appear fast.
List<String> subnetHosts(String localIp) {
  final parts = localIp.split('.');
  if (parts.length != 4) return [];
  final prefix = parts.take(3).join('.');
  final self = int.tryParse(parts[3]);
  if (self == null) return [];
  const priority = [50, 100, 200, 51, 101, 150, 10, 20, 30, 40, 60, 70, 80, 90];
  final ordered = <int>[
    for (final h in priority)
      if (h != self) h,
    for (var h = 1; h <= 254; h++)
      if (h != self && !priority.contains(h)) h,
  ];
  return [for (final h in ordered) '$prefix.$h'];
}

/// Pick the tablet's LAN IPv4 from interface [addresses]: private
/// ranges first (192.168/10/172.16-31), never loopback/link-local.
String? pickLocalIpv4(List<String> addresses) {
  bool isPrivate(String ip) {
    final p = ip.split('.').map(int.tryParse).toList();
    if (p.length != 4 || p.any((e) => e == null)) return false;
    if (p[0] == 192 && p[1] == 168) return true;
    if (p[0] == 10) return true;
    if (p[0] == 172 && p[1]! >= 16 && p[1]! <= 31) return true;
    return false;
  }

  for (final ip in addresses) {
    if (isPrivate(ip)) return ip;
  }
  for (final ip in addresses) {
    if (!ip.startsWith('127.') && !ip.startsWith('169.254.')) return ip;
  }
  return null;
}

/// ESC/POS printing for kitchen receipt printers (Wi-Fi + Bluetooth).
///
/// Printing is ONLY ever triggered by an explicit tap on
/// "Imprimer" — there is no auto-print anywhere in the app.
/// Works in demo mode too (receipt carries a DÉMO line).
class PrinterService {
  const PrinterService();

  static const int _width = 42; // 80mm paper, Font A

  /// Plain-text receipt (preview), RusHour hierarchy, cleaner:
  /// provider huge, big order #, brand-location, placed +
  /// prepare-for, customer, items bold-style, total big.
  String buildReceiptText(
    KitchenOrder order, {
    required String restaurantName,
    required bool demoMode,
    String storefrontUrl = '',
  }) {
    final lines = <String>[];
    String center(String s) =>
        s.length >= _width ? s : '${' ' * ((_width - s.length) ~/ 2)}$s';
    String row(String left, String right) {
      final gap = _width - left.length - right.length;
      return gap <= 0 ? '$left $right' : '$left${' ' * gap}$right';
    }

    String money(int c) =>
        '${(c / 100).toStringAsFixed(2).replaceAll('.', ',')} EUR';
    String hm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    String dm(DateTime t) =>
        '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';
    final prepareFor = order.scheduledFor ??
        order.promisedAt ??
        order.receivedAt.add(Duration(minutes: order.prepMinutes));

    lines.add(center(order.provider.label.toUpperCase()));
    lines.add(center(order.displayNumber));
    if (order.isScheduled) {
      lines.add(center('*** PROGRAMMEE ${hm(order.scheduledFor!)} ***'));
    }
    final brandLoc = order.brandName.trim().isNotEmpty
        ? order.brandName.trim()
        : restaurantName;
    lines.add(center(brandLoc.toUpperCase()));
    if (demoMode) lines.add(center('*** DEMO ***'));
    lines.add('=' * _width);
    lines.add(row(
        'Commande passee', '${dm(order.receivedAt)} ${hm(order.receivedAt)}'));
    lines.add(row('A preparer pour', hm(prepareFor)));
    lines.add('-' * _width);
    lines.add(order.customerName.toUpperCase() +
        (order.customerOrderCount == 0 ? '  (nouveau client)' : ''));
    if (order.customerPhone?.trim().isNotEmpty ?? false) {
      lines.add('Tel : ${order.customerPhone!.trim()}');
    }
    if (order.deliveryPin?.trim().isNotEmpty ?? false) {
      lines.add('Code : ${order.deliveryPin!.trim()}');
    }
    lines.add(order.cutleryCount == null || order.cutleryCount == 0
        ? 'Pas de couverts'
        : 'Couverts : ${order.cutleryCount}');
    if (order.courierName != null) lines.add('Livreur : ${order.courierName}');
    final earlyNote = order.note?.trim();
    if (earlyNote != null && earlyNote.isNotEmpty) {
      lines.add('-' * _width);
      lines.add('*** INSTRUCTIONS CLIENT ***');
      lines.add(earlyNote);
    }
    lines.add('-' * _width);
    for (final item in order.items) {
      lines.add(row('${item.quantity} x ${item.name.toUpperCase()}',
          money(item.lineTotalCents)));
      for (final mod in item.modifiers) {
        final prefix = mod.isWarning ? '  !! ' : '    - ';
        lines.add(mod.priceCents == 0
            ? '$prefix${mod.name}'
            : row('$prefix${mod.name}', money(mod.totalCents)));
      }
      final instr = item.instructions?.trim();
      if (instr != null && instr.isNotEmpty) lines.add('    >> $instr');
    }
    final note = order.note?.trim();
    if (note != null && note.isNotEmpty) {
      lines.add('-' * _width);
      lines.add('NOTE : $note');
    }
    lines.add('-' * _width);
    if (order.discountCents > 0) {
      lines.add(row('Remise', '-${money(order.discountCents)}'));
    }
    lines.add(row('Nombre de produits', '${order.itemCount}'));
    lines.add('=' * _width);
    lines.add(row('TOTAL', money(order.totalCents)));
    lines.add('');
    final url = storefrontUrl.trim();
    if (url.isNotEmpty) {
      lines.add(center('-10% en direct sur'));
      lines.add(center(url));
      lines.add(center('[ QR code ]'));
    }
    lines.add(center('Bon service ! - Directo'));
    if (demoMode) lines.add(center('(commande simulee - demo)'));
    return lines.join('\n');
  }

  /// ESC/POS bytes with real size hierarchy: provider 3x,
  /// order # 3x, brand 2x, items/total bold 2x height, QR.
  List<int> buildEscPosBytes(
    KitchenOrder order, {
    required String restaurantName,
    required bool demoMode,
    String storefrontUrl = '',
  }) {
    final out = <int>[];
    void add(List<int> b) => out.addAll(b);
    void text(String s) => add(_encode(s));
    void center() => add([0x1B, 0x61, 1]);
    void left() => add([0x1B, 0x61, 0]);
    void size(int w, int h) => add([0x1D, 0x21, ((w - 1) << 4) | (h - 1)]);
    void bold(bool on) => add([0x1B, 0x45, on ? 1 : 0]);
    String hm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    String money(int c) =>
        '${(c / 100).toStringAsFixed(2).replaceAll('.', ',')} EUR';
    String row(String l, String r) {
      final gap = _width - l.length - r.length;
      return gap <= 0 ? '$l $r\n' : '$l${' ' * gap}$r\n';
    }

    final prepareFor = order.scheduledFor ??
        order.promisedAt ??
        order.receivedAt.add(Duration(minutes: order.prepMinutes));
    add([0x1B, 0x40, 0x1B, 0x74, 19]); // init + CP858
    center();
    bold(true);
    size(3, 3);
    text('${order.provider.label.toUpperCase()}\n');
    size(3, 3);
    text('${order.displayNumber}\n');
    if (order.isScheduled) {
      size(2, 2);
      text('PROGRAMMEE ${hm(order.scheduledFor!)}\n');
    }
    size(2, 1);
    text(
        '${(order.brandName.trim().isNotEmpty ? order.brandName.trim() : restaurantName).toUpperCase()}\n');
    size(1, 1);
    bold(false);
    if (demoMode) text('*** DEMO ***\n');
    left();
    text('${'=' * _width}\n');
    text(row('Commande passee',
        '${order.receivedAt.day.toString().padLeft(2, '0')}/${order.receivedAt.month.toString().padLeft(2, '0')} ${hm(order.receivedAt)}'));
    bold(true);
    size(1, 2);
    text(row('A preparer pour', hm(prepareFor)));
    size(1, 1);
    bold(false);
    text('${'-' * _width}\n');
    bold(true);
    size(1, 2);
    text(
        '${order.customerName.toUpperCase()}${order.customerOrderCount == 0 ? ' (nouveau client)' : ''}\n');
    size(1, 1);
    bold(false);
    if (order.customerPhone?.trim().isNotEmpty ?? false) {
      text('Tel : ${order.customerPhone!.trim()}\n');
    }
    if (order.deliveryPin?.trim().isNotEmpty ?? false) {
      text('Code : ${order.deliveryPin!.trim()}\n');
    }
    text(order.cutleryCount == null || order.cutleryCount == 0
        ? 'Pas de couverts\n'
        : 'Couverts : ${order.cutleryCount}\n');
    if (order.courierName != null) text('Livreur : ${order.courierName}\n');
    text('${'-' * _width}\n');
    for (final item in order.items) {
      bold(true);
      size(1, 2);
      text(row('${item.quantity} x ${item.name.toUpperCase()}',
          money(item.lineTotalCents)));
      size(1, 1);
      bold(false);
      for (final mod in item.modifiers) {
        final prefix = mod.isWarning ? '  !! ' : '    - ';
        text(mod.priceCents == 0
            ? '$prefix${mod.name}\n'
            : row('$prefix${mod.name}', money(mod.totalCents)));
      }
      final instr = item.instructions?.trim();
      if (instr != null && instr.isNotEmpty) text('    >> $instr\n');
    }
    final note = order.note?.trim();
    if (note != null && note.isNotEmpty) {
      text('${'-' * _width}\nNOTE : $note\n');
    }
    text('${'-' * _width}\n');
    if (order.discountCents > 0) {
      text(row('Remise', '-${money(order.discountCents)}'));
    }
    text(row('Nombre de produits', '${order.itemCount}'));
    text('${'=' * _width}\n');
    bold(true);
    size(2, 2);
    center();
    text('TOTAL ${money(order.totalCents)}\n');
    left();
    size(1, 1);
    bold(false);
    final url = storefrontUrl.trim();
    if (url.isNotEmpty) {
      center();
      text('-10% en direct sur\n$url\n');
      add(qrCodeBytes(url));
      text('\n');
    }
    center();
    text('Bon service ! - Directo\n');
    if (demoMode) text('(commande simulee - demo)\n');
    left();
    add([0x1B, 0x64, 4, 0x1D, 0x56, 0x42, 0x00]);
    return out;
  }

  /// ESC/POS QR code (GS ( k): model 2, module size 6,
  /// error correction M, store [data], print.
  List<int> qrCodeBytes(String data) {
    final bytes = _encode(data);
    final storeLen = bytes.length + 3;
    return <int>[
      0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00, // model 2
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, 0x06, // module size 6
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, 0x31, // EC level M
      0x1D, 0x28, 0x6B, storeLen & 0xFF, (storeLen >> 8) & 0xFF,
      0x31, 0x50, 0x30, ...bytes, // store data
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30, // print
    ];
  }

  /// Send the receipt to a network printer. Throws
  /// [PrinterException] with a French message on failure.
  Future<void> printOrder(
    KitchenOrder order, {
    required String host,
    required int port,
    required String restaurantName,
    required bool demoMode,
    String storefrontUrl = '',
  }) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) {
      throw PrinterException(
        "Aucune imprimante configurée. Renseignez l'adresse IP "
        'dans Réglages.',
      );
    }
    try {
      await sendPrinterBytes(
        trimmed,
        port,
        buildEscPosBytes(
          order,
          restaurantName: restaurantName,
          demoMode: demoMode,
          storefrontUrl: storefrontUrl,
        ),
      );
    } on PrinterSocketException catch (e) {
      throw PrinterException(
        e.kind == 'timeout'
            ? "L'imprimante ne répond pas ($trimmed:$port)."
            : 'Imprimante injoignable ($trimmed:$port). Vérifiez '
                "qu'elle est allumée et sur le même réseau Wi-Fi.",
      );
    }
  }

  /// Light reachability probe for the configured printer —
  /// never prints. Wi-Fi: TCP connect to host:port (short
  /// timeout). Bluetooth: null (cannot probe without connecting
  /// and disturbing the printer; last print outcome governs).
  /// Null also when nothing is configured. Feeds the top-bar
  /// warning pill and the device heartbeat printer status.
  Future<bool?> probeConfigured({
    required PrinterKind kind,
    String host = '',
    int port = 9100,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    switch (kind) {
      case PrinterKind.wifi:
        if (host.trim().isEmpty) return null;
        return probePrinter(host.trim(), port, timeout);
      case PrinterKind.bluetooth:
      case PrinterKind.none:
        return null;
    }
  }

  static const MethodChannel _btChannel =
      MethodChannel('directo/printer_bluetooth');

  /// Scan the local Wi-Fi subnet for ESC/POS printers (port 9100).
  /// Probes the /24 around the tablet's own IP with short timeouts,
  /// [concurrency] sockets at a time. [onProgress] reports
  /// (probed, total, foundSoFar) for the Réglages UI.
  Future<List<DiscoveredPrinter>> scanWifiPrinters({
    int port = 9100,
    Duration timeout = const Duration(milliseconds: 350),
    int concurrency = 32,
    void Function(int probed, int total, int found)? onProgress,
  }) async {
    final List<String> addresses;
    try {
      addresses = await localIpv4Addresses();
    } catch (_) {
      throw PrinterException(
        'Impossible de lire le réseau Wi-Fi de la tablette.',
      );
    }
    final localIp = pickLocalIpv4(addresses);
    if (localIp == null) {
      throw PrinterException(
        'Aucun réseau Wi-Fi détecté. Connectez la tablette au '
        'Wi-Fi du restaurant puis réessayez.',
      );
    }
    final hosts = subnetHosts(localIp);
    final found = <DiscoveredPrinter>[];
    var probed = 0;
    var index = 0;

    Future<void> worker() async {
      while (index < hosts.length) {
        final host = hosts[index++];
        if (await probePrinter(host, port, timeout)) {
          found.add(DiscoveredPrinter(
            kind: PrinterKind.wifi,
            name: 'Imprimante $host',
            ip: host,
            port: port,
          ));
        }
        probed++;
        onProgress?.call(probed, hosts.length, found.length);
      }
    }

    await Future.wait([
      for (var i = 0; i < concurrency; i++) worker(),
    ]);
    found.sort((a, b) => a.ip.compareTo(b.ip));
    return found;
  }

  /// Paired Bluetooth devices (printers are paired in Android
  /// settings first). Throws [PrinterException] with a French
  /// message when Bluetooth is off / permission denied / absent.
  Future<List<DiscoveredPrinter>> listPairedBluetooth() async {
    try {
      final raw = await _btChannel.invokeListMethod<dynamic>('listPaired');
      if (raw == null) return [];
      return [
        for (final entry in raw)
          if (entry is Map)
            DiscoveredPrinter(
              kind: PrinterKind.bluetooth,
              name: (entry['name'] as String?)?.trim().isNotEmpty == true
                  ? entry['name'] as String
                  : 'Appareil Bluetooth',
              address: entry['address'] as String? ?? '',
            ),
      ].where((d) => d.address.isNotEmpty).toList();
    } on PlatformException catch (e) {
      throw PrinterException(_bluetoothMessage(e));
    } on MissingPluginException {
      throw PrinterException(
        'Bluetooth non disponible sur cet appareil.',
      );
    }
  }

  String _bluetoothMessage(PlatformException e) => switch (e.code) {
        'PERMISSION' =>
          'Autorisation Bluetooth refusée. Autorisez Directo dans '
              'les réglages Android, puis réessayez.',
        'DISABLED' => 'Bluetooth désactivé. Activez-le puis réessayez.',
        'NO_BLUETOOTH' => 'Bluetooth non disponible sur cet appareil.',
        'CONNECT' => "Impossible de se connecter à l'imprimante Bluetooth. "
            "Vérifiez qu'elle est allumée et appairée.",
        _ => e.message ?? 'Erreur Bluetooth.',
      };

  /// Send raw ESC/POS [bytes] to a paired Bluetooth printer (SPP).
  Future<void> printBluetoothBytes(String address, List<int> bytes) async {
    if (address.trim().isEmpty) {
      throw PrinterException(
        'Aucune imprimante Bluetooth sélectionnée (Réglages).',
      );
    }
    try {
      await _btChannel.invokeMethod<void>('print', <String, dynamic>{
        'address': address.trim(),
        'bytes': Uint8List.fromList(bytes),
      });
    } on PlatformException catch (e) {
      throw PrinterException(_bluetoothMessage(e));
    } on MissingPluginException {
      throw PrinterException(
        'Bluetooth non disponible sur cet appareil.',
      );
    }
  }

  /// Print [order] on the Bluetooth printer at [address].
  Future<void> printOrderBluetooth(
    KitchenOrder order, {
    required String address,
    required String restaurantName,
    required bool demoMode,
    String storefrontUrl = '',
  }) {
    return printBluetoothBytes(
      address,
      buildEscPosBytes(
        order,
        restaurantName: restaurantName,
        demoMode: demoMode,
        storefrontUrl: storefrontUrl,
      ),
    );
  }

  /// Test ticket bytes ("TEST DIRECTO" + restaurant + mode).
  List<int> buildTestBytes({
    required String restaurantName,
    required bool demoMode,
  }) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final text = [
      'DIRECTO - TEST IMPRIMANTE',
      restaurantName.toUpperCase(),
      if (demoMode) '*** DEMO ***',
      '=' * _width,
      'Si vous lisez ce ticket,',
      "l'imprimante est bien configuree.",
      'Heure du test : $hh:$mm',
      '=' * _width,
      'Bon service !',
    ].join('\n');
    return <int>[
      0x1B, 0x40, // init
      0x1B, 0x74, 19, // CP858
      0x1B, 0x45, 1, // bold
      ..._encode('$text\n'),
      0x1B, 0x45, 0,
      0x1B, 0x64, 4, // feed
      0x1D, 0x56, 0x42, 0x00, // partial cut
    ];
  }

  /// Explicit test print to a Wi-Fi printer.
  Future<void> printTestWifi({
    required String host,
    required int port,
    required String restaurantName,
    required bool demoMode,
  }) async {
    try {
      await sendPrinterBytes(
        host.trim(),
        port,
        buildTestBytes(
          restaurantName: restaurantName,
          demoMode: demoMode,
        ),
      );
    } on PrinterSocketException catch (e) {
      throw PrinterException(
        e.kind == 'timeout'
            ? "L'imprimante ne répond pas (${host.trim()}:$port)."
            : 'Imprimante injoignable (${host.trim()}:$port).',
      );
    }
  }

  /// Minimal CP858 encoding for French text; unknown chars
  /// degrade to their ASCII base or '?'.
  List<int> _encode(String s) {
    const map = <String, int>{
      'é': 0x82,
      'è': 0x8A,
      'ê': 0x88,
      'ë': 0x89,
      'à': 0x85,
      'â': 0x83,
      'ä': 0x84,
      'î': 0x8C,
      'ï': 0x8B,
      'ô': 0x93,
      'ö': 0x94,
      'ù': 0x97,
      'û': 0x96,
      'ü': 0x81,
      'ç': 0x87,
      'ÿ': 0x98,
      'É': 0x90,
      'È': 0xD4,
      'À': 0xB7,
      'Ç': 0x80,
      '€': 0xD5,
      '—': 0x2D,
      '–': 0x2D,
      '’': 0x27,
      '«': 0xAE,
      '»': 0xAF,
    };
    final out = <int>[];
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      if (rune < 0x80) {
        out.add(rune);
      } else {
        out.add(map[ch] ?? 0x3F);
      }
    }
    return out;
  }
}

class PrinterException implements Exception {
  const PrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}
