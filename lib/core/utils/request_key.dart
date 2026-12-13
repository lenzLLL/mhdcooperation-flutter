import 'dart:convert';
import 'dart:math';

/// Un numéro unique par intention de déplacer de l'argent. La même demande renvoyée
/// (réponse perdue, bouton touché deux fois) garde son numéro : le serveur rend alors
/// le premier retrait au lieu d'en lancer un second. Il change dès que la demande
/// change, et après chaque réussite ([done]).
class RequestKey {
  static final _random = Random.secure();
  String _of = '';
  String _key = '';

  String keyFor(Map<String, dynamic> request) {
    final of = jsonEncode(request);
    if (_key.isEmpty || _of != of) {
      _of = of;
      _key = List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    }
    return _key;
  }

  void done() => _key = '';
}
