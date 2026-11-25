/// Commission K-Pay sur un retrait, et calcul du montant à envoyer pour que le
/// bénéficiaire reçoive exactement le montant voulu. Miroir de
/// `src/lib/payments/fees.ts` côté web (qui prime) : ici, uniquement pour
/// l'affichage ; le serveur refait le calcul et fixe le montant réel.
library;

/// Commission K-Pay sur un retrait, en points de base (200 = 2 %).
const int kpayWithdrawalFeeBps = 200;
const int _bps = 10000;

/// Commission K-Pay sur un paiement reçu (4 %), affichée dans le détail du solde.
const double kpayCollectionFeeRate = 0.04;

/// Commission retenue sur un montant envoyé (arrondie au franc supérieur).
int withdrawalFee(int sent) => (sent * kpayWithdrawalFeeBps / _bps).ceil();

/// Ce que le bénéficiaire reçoit quand on envoie `sent` à K-Pay.
int netReceivedForWithdrawal(int sent) => sent - withdrawalFee(sent);

/// Montant à envoyer pour que le bénéficiaire reçoive exactement `net`.
int amountToSendForNet(int net) {
  var sent = (net * _bps / (_bps - kpayWithdrawalFeeBps)).ceil();
  while (netReceivedForWithdrawal(sent) < net) {
    sent++;
  }
  while (sent > net && netReceivedForWithdrawal(sent - 1) >= net) {
    sent--;
  }
  return sent;
}

/// Plus grand montant recevable quand le solde vaut `balance` (la commission
/// est prélevée sur ce même solde).
int maxNetForBalance(int balance) {
  if (balance <= 0) return 0;
  var net = (balance * (_bps - kpayWithdrawalFeeBps) / _bps).floor();
  while (net > 0 && amountToSendForNet(net) > balance) {
    net--;
  }
  while (amountToSendForNet(net + 1) <= balance) {
    net++;
  }
  return net;
}
