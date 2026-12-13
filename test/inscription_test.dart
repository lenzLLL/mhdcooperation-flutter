// L'inscription, avec et sans code promo : rien ne se perd, rien ne part deux fois.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mhdcooperation/data/services/auth_service.dart';
import 'package:mhdcooperation/modules/signin/views/signup.dart';
import 'package:mhdcooperation/routes/app_routes.dart';

/// Firebase sans personne de connecté : c'est l'état au moment de s'inscrire.
class _Auth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => null;
}

class _AuthService extends GetxService implements AuthService {
  _AuthService(this.answer);
  final Future<bool> Function() answer;
  final calls = <({String? phone, String? code})>[];

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required String name,
    String? phoneNumber,
    String? city,
    String? referralCode,
  }) {
    calls.add((phone: phoneNumber, code: referralCode));
    return answer();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late HttpServer server;
  late List<String> requests;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _Auth();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests.add(request.uri.toString());
      final known = request.uri.queryParameters['code'] == 'MHD-ABC234';
      request.response
        ..statusCode = known ? 200 : 400
        ..headers.contentType = ContentType.json
        ..write(known ? '{"valid":true}' : '{"error":"Ce code promo n\'existe pas."}')
        ..close();
    });
    dotenv.loadFromString(
      envString: 'MHD_API_BASE_URL=http://127.0.0.1:${server.port}',
    );
  });
  tearDownAll(() => server.close(force: true));
  setUp(() => requests = []);
  tearDown(Get.reset);

  Future<_AuthService> open(
    WidgetTester tester, {
    Future<bool> Function()? answer,
    String code = '',
    String phone = '',
  }) async {
    HttpOverrides.global = null;
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _AuthService(answer ?? () async => true);
    Get.put<AuthService>(service);
    await tester.pumpWidget(
      GetMaterialApp(
        home: const SignupBoard(),
        getPages: [
          GetPage(
            name: AppRoutes.home,
            page: () => const Scaffold(body: Text('Accueil')),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    final fields = find.byType(TextField);
    Future<void> fill(int index, String text) => tester.enterText(fields.at(index), text);
    if (phone.isNotEmpty) await fill(0, phone);
    await fill(1, 'Nina');
    await fill(2, 'nina@exemple.com');
    await fill(3, 'motdepasse');
    await fill(4, code);
    await tester.pump();
    return service;
  }

  final button = find.widgetWithText(ElevatedButton, 'Continuer');

  /// Appuie, puis laisse répondre le petit serveur de l'essai.
  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(button);
    await tester.runAsync(() async {
      await tester.tap(button);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> settle(WidgetTester tester) async {
    // GetX garde une file de messages commune à toute l'application : le nôtre doit
    // être refermé, et la file le savoir, avant l'essai suivant.
    if (Get.isSnackbarOpen) unawaited(Get.closeCurrentSnackbar());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await tester.pump(const Duration(seconds: 61));
  }

  testWidgets('le téléphone saisi est transmis', (tester) async {
    final service = await open(tester, phone: '670000001');
    await submit(tester);
    expect(service.calls.single.phone, '+237670000001');
    expect(find.text('Accueil'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('sans téléphone, l\'indicatif seul n\'est pas enregistré', (tester) async {
    final service = await open(tester);
    await submit(tester);
    expect(service.calls.single.phone, isNull);
    await settle(tester);
  });

  testWidgets('deux appuis : un seul compte', (tester) async {
    final done = Completer<bool>();
    final service = await open(tester, answer: () => done.future);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(ElevatedButton).last, warnIfMissed: false);
    await tester.pump();
    expect(service.calls, hasLength(1));
    done.complete(true);
    await settle(tester);
  });

  testWidgets('code valable : vérifié puis transmis', (tester) async {
    final service = await open(tester, code: 'mhd-abc234');
    await submit(tester);
    expect(requests.single, '/api/promos/parrainage?code=MHD-ABC234');
    expect(service.calls.single.code, 'MHD-ABC234');
    await settle(tester);
  });

  testWidgets('code faux : aucun compte, et la raison', (tester) async {
    final service = await open(tester, code: 'FAUX');
    await submit(tester);
    expect(service.calls, isEmpty);
    expect(find.text("Ce code promo n'existe pas."), findsOneWidget);
    await settle(tester);
  });

  testWidgets('code perdu en route : le compte est créé, et on le dit', (tester) async {
    await open(tester, code: 'MHD-ABC234', answer: () async => false);
    await submit(tester);
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.textContaining('Saisissez-le au moment de payer'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('email déjà pris : message en français', (tester) async {
    await open(
      tester,
      answer: () => throw FirebaseAuthException(code: 'email-already-in-use'),
    );
    await submit(tester);
    expect(find.text('Un compte existe déjà avec cet email.'), findsOneWidget);
    await settle(tester);
  });
}
