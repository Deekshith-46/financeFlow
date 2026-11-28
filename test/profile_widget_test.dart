import 'package:financeflow/features/auth/providers/auth_provider.dart';
import 'package:financeflow/features/profile/screens/profile_screens.dart';
import 'package:financeflow/models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this.user);
  final UserModel user;
  @override
  Future<UserModel?> build() async => user;
}

void main() {
  testWidgets('logout asks for confirmation before invoking callback', (
    tester,
  ) async {
    var loggedOut = false;
    final user = UserModel(
      id: 'logout-user',
      username: 'logout_user',
      displayName: 'Logout User',
      createdAt: DateTime(2024),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(() => _FakeAuthController(user))],
        child: MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              onLogout: () async {
                loggedOut = true;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profile & settings'), findsOneWidget);
    expect(find.text('Logout User'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log out'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Are you sure you want to log out?'),
      findsOneWidget,
    );
    expect(loggedOut, isFalse);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(loggedOut, isFalse);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
  });
}
