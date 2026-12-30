/// Screenshot harness for 2.3.0 device-session UI (1280x800
/// golden renders of the real widgets — NOT device captures).
///
/// Regenerate:
///   flutter test tool/screenshot_devices_test.dart --update-goldens
/// PNGs land in tool/goldens/ and are copied to
/// your_files/directo-screenshots/devices-v23/ for review.
/// Not part of the default `flutter test` suite (tool/, not test/).
import 'package:directo/core/theme.dart';
import 'package:directo/data/device_session.dart';
import 'package:directo/ui/widgets/device_session_widgets.dart';
import 'package:directo/ui/widgets/directo_logo.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-ExtraBold.ttf'));
  await inter.load();
  // Golden-test environment ships no icon/Roboto fonts: load them
  // from the Flutter SDK cache so icons and button labels render
  // as they do on device instead of tofu boxes.
  final roots = [
    Platform.environment['FLUTTER_ROOT'],
    '../toolchain/flutter',
    '${Platform.environment['HOME']}/workspace/toolchain/flutter',
  ].whereType<String>();
  for (final root in roots) {
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    if (!dir.existsSync()) continue;
    Future<void> load(String family, String file) async {
      final bytes = await File('${dir.path}/$file').readAsBytes();
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }

    await load('MaterialIcons', 'MaterialIcons-Regular.otf');
    await load('Roboto', 'Roboto-Regular.ttf');
    await load('Roboto', 'Roboto-Medium.ttf');
    await load('Roboto', 'Roboto-Bold.ttf');
    break;
  }
}

Widget _scene(Widget body) => MaterialApp(
      debugShowCheckedModeBanner: false,
      // Golden env has no default font: pin button labels to the
      // loaded Inter (on device they inherit Inter/Roboto).
      theme: DirectoTheme.light.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            textStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            textStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            textStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      home: Scaffold(
        backgroundColor: DirectoColors.bg,
        // Explicit button textStyles carry no fontFamily; give
        // them Inter to inherit (device default font otherwise).
        body: DefaultTextStyle(
          style: TextStyle(fontFamily: 'Inter', color: DirectoColors.ink),
          child: body,
        ),
      ),
    );

Widget _topBar({required bool printerOffline}) => Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: DirectoColors.card,
        border: Border(bottom: BorderSide(color: DirectoColors.border)),
      ),
      child: Row(children: [
        DirectoLogo(height: 32),
        SizedBox(width: 20),
        LocationSelector(
          locations: const [
            DeviceLocation(id: 'loc-bougival', name: 'Bougival'),
            DeviceLocation(id: 'loc-lyon', name: 'Lyon 7e'),
          ],
          selected: const DeviceLocation(id: 'loc-bougival', name: 'Bougival'),
          locked: false,
          fallbackLabel: 'Bougival',
          onSelected: (_) {},
        ),
        SizedBox(width: 10),
        AccountSelector(
          candidates: const [
            AccountCandidate(accountId: 'acc-a', name: 'Compte Bougival'),
            AccountCandidate(accountId: 'acc-b', name: 'Compte Lyon'),
          ],
          selectedAccountId: 'acc-a',
          onSelected: (_) {},
        ),
        Spacer(),
        PrinterStatusPill(
          status: printerOffline
              ? PrinterStatus.offline
              : PrinterStatus.online,
          hasPrinter: true,
        ),
        if (printerOffline) SizedBox(width: 12),
        Container(
          height: 48,
          padding: EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DirectoColors.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DirectoColors.green,
              ),
            ),
            SizedBox(width: 9),
            Text(
              'Ouvert · connecté',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DirectoColors.secondary,
              ),
            ),
          ]),
        ),
        SizedBox(width: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () {},
            icon: Icon(Icons.pause, size: 20),
            label: Text('Pause',
                style: TextStyle(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: DirectoColors.charcoal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ]),
    );

Widget _card({required String title, required List<Widget> children}) =>
    Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: DirectoColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DirectoColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: DirectoColors.ink,
            ),
          ),
          SizedBox(height: 16),
          ...children,
        ],
      ),
    );

Widget _locationRow(String name, bool selected, {bool locked = false}) =>
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        selected ? Icons.check_circle : Icons.location_on_outlined,
        color: selected ? DirectoColors.green : DirectoColors.terracotta,
      ),
      title: Text(
        name,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: DirectoColors.ink,
        ),
      ),
      subtitle: locked
          ? Text('Assigné à ce compte — non modifiable')
          : null,
      trailing: locked
          ? Icon(Icons.lock_outline, size: 19, color: DirectoColors.faint)
          : null,
    );

void main() {
  setUpAll(_loadFonts);

  Future<void> pumpScene(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_scene(body));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('01 account + location selector', (tester) async {
    await pumpScene(
      tester,
      Column(children: [
        _topBar(printerOffline: false),
        Expanded(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _card(
                    title: 'Mon établissement',
                    children: [
                      Text(
                        'COMPTE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: DirectoColors.faint,
                        ),
                      ),
                      SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AccountSelector(
                          candidates: const [
                            AccountCandidate(
                                accountId: 'acc-a', name: 'Compte Bougival'),
                            AccountCandidate(
                                accountId: 'acc-b', name: 'Compte Lyon'),
                          ],
                          selectedAccountId: 'acc-a',
                          onSelected: (_) {},
                        ),
                      ),
                      SizedBox(height: 22),
                      Text(
                        'ÉTABLISSEMENT DE CETTE TABLETTE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: DirectoColors.faint,
                        ),
                      ),
                      _locationRow('Bougival', true),
                      _locationRow('Lyon 7e', false),
                      SizedBox(height: 8),
                      Text(
                        'Le changement de compte ferme le flux et '
                        'efface les commandes de l\'ancien compte '
                        'avant de charger le nouveau.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 24),
                Expanded(
                  child: _card(
                    title: 'Équipe (établissement assigné)',
                    children: [
                      _locationRow('Bougival', true, locked: true),
                      SizedBox(height: 8),
                      Text(
                        'Un membre d\'équipe ne voit que son '
                        'établissement : aucun autre choix n\'est '
                        'proposé sur la tablette.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/01-compte-etablissement.png'),
    );
  });

  testWidgets('02 printer warning + duplicate print', (tester) async {
    await pumpScene(
      tester,
      Column(children: [
        _topBar(printerOffline: true),
        PrinterWarningBanner(
          printerLabel: 'Imprimante 192.168.1.50',
          onProbe: () {},
          onOpenSettings: () {},
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _card(
                    title: 'Imprimantes',
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                        decoration: BoxDecoration(
                          color: Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DirectoColors.red),
                        ),
                        child: Row(children: [
                          Icon(Icons.print_disabled_outlined,
                              color: DirectoColors.red),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Imprimante hors ligne — vérifiez '
                              'qu\'elle est allumée et sur le même '
                              'réseau Wi-Fi.',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: DirectoColors.ink,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () {},
                            child: Text('Revérifier'),
                          ),
                        ]),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Vérification automatique toutes les 60 s '
                        '(sans imprimer). L\'état est aussi envoyé '
                        'au serveur dans le signal de présence de '
                        'la tablette.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 24),
                Expanded(
                  child: _card(
                    title: 'Ticket déjà imprimé',
                    children: [
                      Text(
                        alreadyPrintedMessage(
                            DateTime(2026, 12, 30, 14, 32)),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.ink,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Un second tap sur Imprimer demande '
                        'confirmation au lieu de produire un '
                        'ticket en double en cuisine.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                      SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {},
                            child: Text('Annuler'),
                          ),
                          SizedBox(width: 10),
                          FilledButton(
                            onPressed: () {},
                            child: Text('Réimprimer'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/02-imprimante-hors-ligne.png'),
    );
  });

  testWidgets('03 blocked session', (tester) async {
    await pumpScene(
      tester,
      Column(children: [
        _topBar(printerOffline: false),
        Expanded(
          child: SessionBlockedView(
            message: 'Aucun établissement rattaché à ce compte. '
                'Contactez Directo pour activer cette tablette.',
            onRetry: () {},
            onLogout: () {},
          ),
        ),
      ]),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/03-tablette-non-activee.png'),
    );
  });
}
