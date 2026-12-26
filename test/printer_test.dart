import 'package:directo/data/printer_service.dart';
import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const printer = PrinterService();
  final order = KitchenOrder(
    id: 'demo-1',
    displayNumber: '#1043',
    provider: Provider.deliveroo,
    status: OrderStatus.nouvelle,
    customerName: 'Karim B.',
    items: const [
      OrderItem(
        name: 'Tacos XL',
        quantity: 2,
        unitPriceCents: 1200,
        modifiers: [
          OrderModifier(name: 'ALLERGIE ARACHIDE'),
          OrderModifier(name: 'Sauce algérienne', priceCents: 50),
        ],
        instructions: 'Sans oignon',
      ),
    ],
    totalCents: 2450,
    receivedAt: DateTime(2026, 12, 25, 19, 30),
  );

  test('receipt contains order, allergy, total and demo line', () {
    final text = printer.buildReceiptText(
      order,
      restaurantName: 'Tacos & Co',
      demoMode: true,
    );
    expect(text, contains('#1043'));
    expect(text, contains('DELIVEROO'));
    expect(text, contains('A preparer pour'));
    expect(text, contains('Pas de couverts'));
    expect(text, contains('Nombre de produits'));
    expect(text, contains('Directo'));
    expect(text, contains('ALLERGIE ARACHIDE'));
    expect(text, contains('Sans oignon'));
    expect(text, contains('24,50 EUR'));
    expect(text, contains('DEMO'));
  });

  test('live receipt has no demo line', () {
    final text = printer.buildReceiptText(
      order,
      restaurantName: 'Tacos & Co',
      demoMode: false,
    );
    expect(text, isNot(contains('DEMO')));
  });

  test('escpos bytes init and cut', () {
    final bytes = printer.buildEscPosBytes(
      order,
      restaurantName: 'Tacos & Co',
      demoMode: true,
    );
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
  });

  test('print without IP throws French guidance', () async {
    expect(
      () => printer.printOrder(
        order,
        host: '',
        port: 9100,
        restaurantName: 'Tacos & Co',
        demoMode: true,
      ),
      throwsA(isA<PrinterException>()),
    );
  });

  group('wifi autoscan logic', () {
    test('subnetHosts covers /24 minus self, priority first', () {
      final hosts = subnetHosts('192.168.1.42');
      expect(hosts.length, 253);
      expect(hosts, isNot(contains('192.168.1.42')));
      expect(hosts, isNot(contains('192.168.1.0')));
      expect(hosts, isNot(contains('192.168.1.255')));
      expect(hosts.first, '192.168.1.50');
      expect(hosts.toSet().length, hosts.length);
    });

    test('subnetHosts rejects malformed ip', () {
      expect(subnetHosts('not-an-ip'), isEmpty);
      expect(subnetHosts(''), isEmpty);
    });

    test('pickLocalIpv4 prefers private LAN over loopback/link-local', () {
      expect(
        pickLocalIpv4(['127.0.0.1', '169.254.1.2', '192.168.0.17']),
        '192.168.0.17',
      );
      expect(pickLocalIpv4(['10.0.0.5', '192.168.1.5']), '10.0.0.5');
      expect(pickLocalIpv4(['172.20.1.5']), '172.20.1.5');
      expect(pickLocalIpv4(['127.0.0.1']), isNull);
      expect(pickLocalIpv4(const []), isNull);
    });

    test('test ticket bytes init and cut', () {
      final bytes = printer.buildTestBytes(
        restaurantName: 'Tacos & Co',
        demoMode: true,
      );
      expect(bytes.sublist(0, 2), [0x1B, 0x40]);
      expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    });
  });
  test('receipt QR storefront line and escpos QR command', () {
    const url = 'https://commander.example.fr';
    final text = printer.buildReceiptText(
      order,
      restaurantName: 'Tacos & Co',
      demoMode: true,
      storefrontUrl: url,
    );
    expect(text, contains('-10% en direct'));
    expect(text, contains(url));
    final bytes = printer.buildEscPosBytes(
      order,
      restaurantName: 'Tacos & Co',
      demoMode: true,
      storefrontUrl: url,
    );
    // GS ( k print QR sequence present.
    final joined = bytes.join(',');
    expect(joined, contains('29,40,107,3,0,49,81,48'));
    expect(printer.qrCodeBytes(url).length, greaterThan(url.length));
  });
}
