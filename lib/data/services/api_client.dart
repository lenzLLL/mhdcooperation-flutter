import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mhdcooperation/data/services/auth_service.dart';
import 'package:mhdcooperation/routes/app_routes.dart';

const _offlineMessage =
    'Impossible de joindre le serveur. Vérifiez votre connexion Internet puis réessayez.';

/// Codes Firebase d'une session qui ne peut plus produire de jeton : mot de
/// passe changé ou réinitialisé, compte supprimé ou désactivé.
const _expiredSessionCodes = {
  'user-token-expired',
  'user-not-found',
  'user-disabled',
  'invalid-user-token',
  'invalid-credential',
};

/// Appelle l'API MhD (Next.js) en s'authentifiant avec le jeton Firebase de
/// l'utilisateur courant. Le mobile n'écrit plus dans Firestore : le serveur
/// est seul à décider des montants et des statuts.
///
/// Chaque échec devient une [ApiException] au message lisible : avant, une
/// session expirée ou une coupure réseau finissait en « Une erreur est
/// survenue » sans que personne sache quoi corriger.
class ApiClient {
  String get _baseUrl => dotenv.env['MHD_API_BASE_URL'] ?? '';

  /// Évite de lancer plusieurs déconnexions quand plusieurs appels échouent ensemble.
  static bool _handlingExpiredSession = false;

  /// Le message hors ligne, suivi de l'adresse visée et de la vraie cause : sans
  /// elles, une adresse fausse, un certificat refusé et un compte injoignable se
  /// ressemblent (constaté sur iPhone, 2026-12-17).
  ApiException _injoignable(String cause) {
    final hote = Uri.tryParse(_baseUrl)?.host ?? '';
    final adresse = hote.isEmpty ? 'adresse du serveur absente' : hote;
    return ApiException('$_offlineMessage\n($adresse · $cause)');
  }

  Future<Map<String, String>> _headers() async {
    String? token;
    try {
      token = await FirebaseAuth.instance.currentUser?.getIdToken();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') throw _injoignable('compte : ${e.code}');
      if (_expiredSessionCodes.contains(e.code)) throw _expiredSession();
      throw ApiException('Connexion à votre compte impossible (${e.code}). Réessayez.');
    }
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// L'application se croyait connectée, mais Firebase ou le serveur refuse la
  /// session : on déconnecte proprement et on renvoie vers la connexion.
  SessionExpiredException _expiredSession() {
    if (!_handlingExpiredSession) {
      _handlingExpiredSession = true;
      Future.microtask(() async {
        try {
          if (Get.isRegistered<AuthService>()) {
            await Get.find<AuthService>().signOut();
          } else {
            await FirebaseAuth.instance.signOut();
          }
        } catch (e) {
          debugPrint('[ApiClient] déconnexion après session expirée : $e');
        }
        Get.offAllNamed(AppRoutes.login);
        Get.snackbar(
          'Session expirée',
          'Reconnectez-vous pour continuer.',
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 5),
        );
        _handlingExpiredSession = false;
      });
    }
    return SessionExpiredException();
  }

  /// Envoie la requête et traduit les échecs réseau en message lisible.
  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiException('Le serveur met trop de temps à répondre. Réessayez dans un instant.');
    } on SocketException catch (e) {
      throw _injoignable('réseau : ${e.osError?.message ?? e.message}');
    } on HandshakeException catch (e) {
      throw _injoignable('certificat : ${e.osError?.message ?? e.message}');
    } on http.ClientException catch (e) {
      throw _injoignable('envoi : ${e.message}');
    }
  }

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode == 413) {
      throw ApiException('Le fichier dépasse la taille maximale de 4 Mo.');
    }
    Map<String, dynamic>? decoded;
    try {
      decoded = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      decoded = null;
    }
    if (res.statusCode == 401) throw _expiredSession();
    if (res.statusCode >= 400) {
      // L'API explique ses refus (paiement, code, dossier…) : les remonter tels
      // quels, sinon l'utilisateur ne sait pas quoi corriger.
      throw ApiException(
        decoded?['error']?.toString() ?? 'Le serveur a refusé la demande (code ${res.statusCode}).',
      );
    }
    if (decoded == null) {
      throw ApiException('Réponse inattendue du serveur (code ${res.statusCode}). Réessayez.');
    }
    return decoded;
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final headers = await _headers();
    return _decode(await _send(() => http.post(
          Uri.parse('$_baseUrl$path'),
          headers: headers,
          body: jsonEncode(body),
        )));
  }

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    final headers = await _headers();
    return _decode(await _send(() => http.patch(
          Uri.parse('$_baseUrl$path'),
          headers: headers,
          body: jsonEncode(body),
        )));
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final headers = await _headers();
    return _decode(await _send(() => http.delete(Uri.parse('$_baseUrl$path'), headers: headers)));
  }

  /// Envoi d'un fichier en multipart (champ `file`), avec son type MIME : le
  /// serveur refuse tout format qui n'est pas explicitement autorisé.
  Future<Map<String, dynamic>> postFile(
    String path, {
    required File file,
    required String contentType,
    Map<String, String> fields = const {},
  }) async {
    final headers = await _headers();
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl$path'))
      ..headers.addAll(headers)
      ..fields.addAll(fields)
      ..files.add(await http.MultipartFile.fromPath(
        'file',
        file.path,
        contentType: MediaType.parse(contentType),
      ));
    // Le Content-Type JSON des autres appels écraserait la frontière multipart.
    request.headers.remove('Content-Type');
    return _decode(await _send(() async => http.Response.fromStream(await request.send())));
  }

  Future<Map<String, dynamic>> get(String path) async {
    final headers = await _headers();
    return _decode(await _send(() => http.get(Uri.parse('$_baseUrl$path'), headers: headers)));
  }
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// Session refusée (jeton invalide ou absent) : l'application déconnecte et
/// renvoie vers l'écran de connexion.
class SessionExpiredException extends ApiException {
  SessionExpiredException() : super('Votre session a expiré. Reconnectez-vous pour continuer.');
}
