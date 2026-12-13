/// Frais du prestataire Mobile Money, tels que le serveur les donne avec le solde
/// (`balance.wallet.rates`) : l'application n'en recopie aucun, ils peuvent changer
/// sans mise à jour. Mêmes calculs que `src/lib/payments/fees.ts` côté web, qui
/// prime : ici, uniquement pour l'affichage.
class WithdrawalRates {
  final String name;

  /// Commission sur un paiement reçu, en points de base (350 = 3,5 %).
  final int collectionBps;

  /// Commission sur un retrait, et sa part fixe en francs.
  final int withdrawalBps;
  final int withdrawalFixed;

  /// La commission s'ajoute au montant reçu ; sinon elle en est déduite.
  final bool added;

  const WithdrawalRates({
    required this.name,
    required this.collectionBps,
    required this.withdrawalBps,
    required this.withdrawalFixed,
    required this.added,
  });

  factory WithdrawalRates.fromJson(Map<String, dynamic> json) => WithdrawalRates(
    name: json['name']?.toString() ?? 'Mobile Money',
    collectionBps: (json['collectionBps'] as num?)?.toInt() ?? 0,
    withdrawalBps: (json['withdrawalBps'] as num?)?.toInt() ?? 0,
    withdrawalFixed: (json['withdrawalFixed'] as num?)?.toInt() ?? 0,
    added: json['withdrawalMode'] == 'added',
  );

  static const int _bps = 10000;

  int _fee(int amount) => (amount * withdrawalBps / _bps).ceil() + withdrawalFixed;

  /// Ce qui sort du solde pour que le bénéficiaire reçoive exactement [net].
  int amountToSendForNet(int net) {
    if (added) return net + _fee(net);
    int received(int sent) => sent - _fee(sent);
    var sent = ((net + withdrawalFixed) * _bps / (_bps - withdrawalBps)).ceil();
    while (received(sent) < net) {
      sent++;
    }
    while (sent > net && received(sent - 1) >= net) {
      sent--;
    }
    return sent;
  }

  /// Plus grand montant recevable avec [balance], commission comprise.
  int maxNetForBalance(int balance) {
    if (balance <= withdrawalFixed) return 0;
    var net = added
        ? ((balance - withdrawalFixed) * _bps / (_bps + withdrawalBps)).floor()
        : (balance * (_bps - withdrawalBps) / _bps - withdrawalFixed).floor();
    while (net > 0 && amountToSendForNet(net) > balance) {
      net--;
    }
    while (amountToSendForNet(net + 1) <= balance) {
      net++;
    }
    return net < 0 ? 0 : net;
  }

  static String _percent(int bps) => '${(bps / 100).toString().replaceFirst(RegExp(r'\.0$'), '').replaceFirst('.', ',')} %';

  /// « 3,5 % ».
  String get collectionLabel => _percent(collectionBps);

  /// « 3,2 % + 50 FCFA ».
  String get withdrawalLabel =>
      withdrawalFixed > 0 ? '${_percent(withdrawalBps)} + $withdrawalFixed FCFA' : _percent(withdrawalBps);
}
