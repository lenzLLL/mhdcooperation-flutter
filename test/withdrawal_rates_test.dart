import 'package:flutter_test/flutter_test.dart';
import 'package:mhdcooperation/core/utils/request_key.dart';
import 'package:mhdcooperation/data/models/withdrawal_rates.dart';

/// Les deux formes de frais que le serveur peut donner (src/lib/payments/fees.ts).
final added = WithdrawalRates.fromJson({
  'name': 'SasPay',
  'collectionBps': 350,
  'withdrawalBps': 320,
  'withdrawalFixed': 50,
  'withdrawalMode': 'added',
});
final deducted = WithdrawalRates.fromJson({
  'name': 'Mobile Money',
  'collectionBps': 400,
  'withdrawalBps': 200,
  'withdrawalFixed': 0,
  'withdrawalMode': 'deducted',
});

void main() {
  test('mêmes montants que le serveur', () {
    expect(added.amountToSendForNet(24000), 24818);
    expect(deducted.amountToSendForNet(24000), 24490);
    expect(added.maxNetForBalance(184200), 178439);
  });

  test('« Tout retirer » tient dans le solde, au franc près', () {
    for (final rates in [added, deducted]) {
      for (final balance in [0, 50, 149, 1000, 24818, 96500, 1234567]) {
        final net = rates.maxNetForBalance(balance);
        expect(net == 0 || rates.amountToSendForNet(net) <= balance, isTrue);
        expect(rates.amountToSendForNet(net + 1) > balance, isTrue);
      }
    }
  });

  test('libellés', () {
    expect(added.collectionLabel, '3,5 %');
    expect(added.withdrawalLabel, '3,2 % + 50 FCFA');
    expect(deducted.withdrawalLabel, '2 %');
  });

  test('un numéro par demande : gardé si elle est renvoyée, changé si elle change', () {
    final keys = RequestKey();
    final first = keys.keyFor({'amount': 1000});
    expect(first, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(keys.keyFor({'amount': 1000}), first);
    final other = keys.keyFor({'amount': 2000});
    expect(other, isNot(first));
    keys.done();
    expect(keys.keyFor({'amount': 2000}), isNot(other));
  });
}
