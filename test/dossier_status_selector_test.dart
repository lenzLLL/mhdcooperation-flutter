import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mhdcooperation/modules/user_dossiers/views/dossier_status_selector.dart';

/// « Changer le statut » tel que l'admin le voit sur la page d'un dossier.
Future<void> ouvrir(WidgetTester tester, String status, {ValueChanged<String>? onChanged}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF1F4A78),
        body: DossierStatusSelector(status: status, onChanged: onChanged ?? (_) {}),
      ),
    ));

String? statutMontre(WidgetTester tester) =>
    tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>)).value;

void main() {
  testWidgets("un dossier en attente de paiement s'ouvre sans écran rouge", (tester) async {
    await ouvrir(tester, 'pending');

    expect(tester.takeException(), isNull);
    expect(statutMontre(tester), 'pending');
  });

  testWidgets('les six statuts du site, dans son ordre et avec ses mots', (tester) async {
    expect(dossierStatusLabels, {
      'pending': 'En attente',
      'paid': 'Payé',
      'en_cours': 'En cours',
      'valide': 'Validé',
      'incomplet': 'Incomplet',
      'rejete': 'Rejeté',
    });
    for (final status in dossierStatusLabels.keys) {
      await ouvrir(tester, status);
      expect(tester.takeException(), isNull, reason: status);
      expect(statutMontre(tester), status, reason: status);
    }
  });

  testWidgets("un statut inconnu laisse le menu vide au lieu d'arrêter l'écran", (tester) async {
    await ouvrir(tester, 'termine');

    expect(tester.takeException(), isNull);
    expect(statutMontre(tester), isNull);
    expect(find.text('Changer le statut'), findsOneWidget);
  });

  testWidgets('choisir un autre statut le transmet, le même ne transmet rien', (tester) async {
    final choisis = <String>[];
    await ouvrir(tester, 'pending', onChanged: choisis.add);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Validé').last);
    await tester.pumpAndSettle();
    expect(choisis, ['valide']);

    await ouvrir(tester, 'valide', onChanged: choisis.add);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Validé').last);
    await tester.pumpAndSettle();
    expect(choisis, ['valide']);
  });
}
