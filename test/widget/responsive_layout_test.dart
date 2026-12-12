import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:eye_monitoring/core/theme/app_theme.dart';
import 'package:eye_monitoring/features/authentication/data/auth_repository.dart';
import 'package:eye_monitoring/features/authentication/domain/user_model.dart';
import 'package:eye_monitoring/features/authentication/presentation/auth_page.dart';
import 'package:eye_monitoring/features/authentication/presentation/auth_provider.dart';
import 'package:eye_monitoring/features/authentication/presentation/splash_page.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Stream<User?> get authStateChanges => const Stream.empty();
  @override
  User? get currentUser => null;
  @override
  Future<UserModel> register({required String email, required String password, String? displayName}) => throw UnimplementedError();
  @override
  Future<UserModel> login({required String email, required String password}) => throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<void> resetPassword({required String email}) async {}
  @override
  Future<UserModel?> getUserProfile(String uid) async => null;
  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child, {ThemeData? theme}) {
  return ChangeNotifierProvider(
    create: (_) => AuthProvider(_FakeAuthRepository()),
    child: MaterialApp(theme: theme ?? AppTheme.light(), home: child),
  );
}

Future<void> _pumpAt(
  WidgetTester tester,
  Widget child, {
  required Size size,
  required double textScale,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: _wrap(child, theme: theme),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.takeException(), isNull);
}

void main() {
  const sizes = [
    Size(360, 640),
    Size(412, 915),
    Size(800, 1280),
    Size(915, 412),
    Size(1280, 800),
  ];
  const scales = [1.0, 1.3, 2.0];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets('Splash has no overflow at ${size.width}x${size.height} @${scale}x', (tester) async {
        await _pumpAt(tester, const SplashPage(), size: size, textScale: scale);
      });
      testWidgets('Auth has no overflow at ${size.width}x${size.height} @${scale}x', (tester) async {
        await _pumpAt(tester, const AuthPage(), size: size, textScale: scale);
      });
      testWidgets('Auth dark has no overflow at ${size.width}x${size.height} @${scale}x', (tester) async {
        await _pumpAt(tester, const AuthPage(), size: size, textScale: scale, theme: AppTheme.dark());
      });
    }
  }
}
