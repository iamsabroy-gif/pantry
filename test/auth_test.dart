import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:testapp/domain/auth_rules.dart';
import 'package:testapp/features/auth/sign_in_screen.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/services/auth_service.dart';

String tokenWithExp(DateTime exp) {
  String enc(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${enc({'alg': 'HS256'})}.'
      '${enc({'sub': 'u1', 'exp': exp.millisecondsSinceEpoch ~/ 1000})}.sig';
}

class FakeAuthService extends AuthService {
  FakeAuthService() : super(baseUrl: 'https://example.test/api');

  AuthSession? session;
  final sentTo = <String>[];

  @override
  Future<int> requestCode(String email) async {
    sentTo.add(email);
    return 60;
  }

  @override
  Future<AuthSession> verify(String email, String code) async {
    if (code != '123456') {
      throw const AuthFailure('wrong_code', attemptsLeft: 4);
    }
    return session = AuthSession(
      email: email,
      expiresAt: DateTime.now().add(const Duration(days: 30)),
    );
  }

  @override
  Future<AuthSession?> currentSession({DateTime? now}) async => session;

  @override
  Future<void> signOut() async => session = null;
}

void main() {
  group('auth rules', () {
    test('normalises and validates emails', () {
      expect(normalizeEmail('  IamSabRoy@Gmail.COM '), 'iamsabroy@gmail.com');
      expect(isValidEmail('a@b.co'), isTrue);
      expect(isValidEmail('a@b'), isFalse);
      expect(isValidEmail('a b@c.com'), isFalse);
    });

    test('masks emails', () {
      expect(maskEmail('iamsabroy@gmail.com'), 'i•••••••y@gmail.com');
      expect(maskEmail('ab@x.io'), 'a•@x.io');
    });

    test('reads token expiry and rejects junk', () {
      final exp = DateTime.utc(2027, 1, 1);
      expect(tokenExpiry(tokenWithExp(exp)), exp);
      expect(tokenExpiry('not-a-token'), isNull);
      expect(tokenExpiry('a.%%%.c'), isNull);
    });

    test('maps server errors to messages', () {
      expect(
        const AuthFailure('wrong_code', attemptsLeft: 1).message,
        "That code isn't right (1 try left).",
      );
      expect(
        const AuthFailure('rate_limited', retryAfter: 40).message,
        'Too many tries. Wait 40 s and try again.',
      );
      expect(
        const AuthFailure('rate_limited', retryAfter: 3600).message,
        'Too many tries. Try again in 60 min.',
      );
      expect(const AuthFailure('whatever').message, contains('went wrong'));
    });
  });

  group('AuthService', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test(
      'verify stores the session; currentSession reads it; signOut clears it',
      () async {
        final exp = DateTime.now().toUtc().add(const Duration(days: 30));
        late http.Request seen;
        final service = AuthService(
          baseUrl: 'https://example.test/api',
          client: MockClient((req) async {
            seen = req;
            return http.Response(
              jsonEncode({'token': tokenWithExp(exp), 'email': 'a@b.com'}),
              200,
            );
          }),
        );

        final session = await service.verify(' A@B.com ', '123456');
        expect(seen.url.toString(), 'https://example.test/api/otp/verify');
        expect(jsonDecode(seen.body), {'email': 'a@b.com', 'code': '123456'});
        expect(session.email, 'a@b.com');
        expect((await service.currentSession())?.email, 'a@b.com');

        await service.signOut();
        expect(await service.currentSession(), isNull);
      },
    );

    test('an expired stored token counts as signed out', () async {
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': tokenWithExp(DateTime.utc(2020)),
        'auth_email': 'a@b.com',
      });
      final service = AuthService(baseUrl: 'https://example.test/api');
      expect(await service.currentSession(), isNull);
    });

    test(
      'server errors and network failures become AuthFailure codes',
      () async {
        AuthService serviceReturning(http.Response Function() respond) =>
            AuthService(
              baseUrl: 'https://example.test/api/',
              client: MockClient((_) async => respond()),
            );

        await expectLater(
          serviceReturning(
            () => http.Response(
              jsonEncode({'error': 'wrong_code', 'attemptsLeft': 3}),
              400,
            ),
          ).verify('a@b.com', '000000'),
          throwsA(
            isA<AuthFailure>()
                .having((e) => e.code, 'code', 'wrong_code')
                .having((e) => e.attemptsLeft, 'attemptsLeft', 3),
          ),
        );
        await expectLater(
          serviceReturning(() => http.Response('<html>502</html>', 502))
              .requestCode('a@b.com'),
          throwsA(
            isA<AuthFailure>().having((e) => e.code, 'code', 'server_error'),
          ),
        );
        await expectLater(
          AuthService(
            baseUrl: 'https://example.test/api',
            client: MockClient((_) => throw http.ClientException('no route')),
          ).requestCode('a@b.com'),
          throwsA(isA<AuthFailure>().having((e) => e.code, 'code', 'offline')),
        );
        await expectLater(
          AuthService(baseUrl: '').requestCode('a@b.com'),
          throwsA(
            isA<AuthFailure>().having((e) => e.code, 'code', 'not_configured'),
          ),
        );
      },
    );
  });

  group('SignInScreen', () {
    Future<FakeAuthService> pumpSignIn(WidgetTester tester) async {
      final fake = FakeAuthService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(fake)],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) =>
                  ref.watch(authProvider).value == null
                  ? const SignInScreen()
                  : const Text('HOME'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return fake;
    }

    testWidgets('email → code → signed in, with a wrong code first', (
      tester,
    ) async {
      final fake = await pumpSignIn(tester);

      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(find.text('Enter a valid email address.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), ' New@User.com ');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(fake.sentTo, ['new@user.com']);
      expect(
        find.textContaining('Code sent to n•w@user.com'),
        findsOneWidget,
      );
      expect(find.text('Resend code in 60 s'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();
      expect(
        find.text("That code isn't right (4 tries left)."),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('resend unlocks after the countdown; change email goes back', (
      tester,
    ) async {
      final fake = await pumpSignIn(tester);

      await tester.enterText(find.byType(TextField), 'a@b.com');
      await tester.tap(find.text('Send code'));
      await tester.pump();

      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Resend code in 30 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      await tester.tap(find.text('Resend code'));
      await tester.pump();
      expect(fake.sentTo, ['a@b.com', 'a@b.com']);

      await tester.tap(find.text('Change email'));
      await tester.pump();
      expect(find.text('Send code'), findsOneWidget);
    });
  });
}
