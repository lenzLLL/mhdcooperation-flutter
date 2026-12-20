import 'package:flutter_test/flutter_test.dart';
import 'package:mhdcooperation/data/constants/services_catalog.dart';

void main() {
  // Les mêmes formules que le site (mhd/src/lib/service-pricing.ts, essai
  // tests/forfaits.test.mjs) : le serveur refuse une formule qu'il ne connaît pas.
  test("les formules CNI sont celles du site, l'Économique en premier", () {
    final cni = cniPasseportOptions.where((o) => o.id.startsWith('cni_')).toList();

    expect(cni.map((o) => [o.id, o.price]).toList(), [
      ['cni_economique', 20000],
      ['cni_simple', 25000],
      ['cni_vip', 30000],
      ['cni_super_vip', 50000],
    ]);
    expect(cni.first.label, 'CNI — Économique');
    expect(cni.first.description, 'Nous constituons votre dossier de CNI ; vous le déposez vous-même.');
  });

  test('le forfait Économique demande les pièces de la CNI', () {
    expect(documentsForSubOption('cni_economique'), [
      'Acte de naissance',
      'Carte originale ou ancienne CNI',
    ]);
  });
}
