import 'dart:io';

import 'package:financeflow/core/theme/app_colors.dart';
import 'package:financeflow/core/theme/app_theme.dart';
import 'package:financeflow/core/utils/currency_formatter.dart';
import 'package:financeflow/core/utils/user_date_formatter.dart';
import 'package:financeflow/core/providers/theme_mode_provider.dart';
import 'package:financeflow/features/auth/providers/auth_provider.dart';
import 'package:financeflow/features/auth/repositories/auth_repository.dart';
import 'package:financeflow/features/profile/providers/app_lock_provider.dart';
import 'package:financeflow/features/profile/screens/profile_screens.dart';
import 'package:financeflow/features/profile/services/app_lock_service.dart';
import 'package:financeflow/features/profile/services/profile_image_service.dart';
import 'package:financeflow/models/user_model.dart';
import 'package:financeflow/shared/widgets/glass_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

class _MemorySessionStore implements SessionStore {
  String? userId;
  @override
  Future<String?> readUserId() async => userId;
  @override
  Future<void> writeUserId(String value) async => userId = value;
  @override
  Future<void> clear() async => userId = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Box<dynamic> users;
  late Box<dynamic> categories;
  late Box<dynamic> transactions;
  late _MemorySessionStore session;
  late AuthRepository auth;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finora_profile_test_');
    Hive.init(directory.path);
    users = await Hive.openBox<dynamic>('users');
    categories = await Hive.openBox<dynamic>('categories');
    transactions = await Hive.openBox<dynamic>('transactions');
    session = _MemorySessionStore();
    auth = AuthRepository(
      users: users,
      categoriesBox: categories,
      transactionsBox: transactions,
      sessionStore: session,
    );
  });

  tearDown(() async {
    await Hive.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test(
    'profile edit persists fields/preferences and keeps password hash',
    () async {
      final user = await auth.register(
        username: 'profile_one',
        password: 'securepass123',
      );
      final oldHash = (users.get(user.id) as Map)['passwordHash'];
      final updated = await auth.updateProfile(
        userId: user.id,
        username: 'profile.updated',
        displayName: 'Finora User',
        profileImagePath: '/private/profile.jpg',
        currencyCode: 'GBP',
        dateFormat: 'yyyy-MM-dd',
        numberFormat: 'en_GB',
      );

      expect(updated.username, 'profile.updated');
      expect(updated.displayName, 'Finora User');
      expect(updated.profileImagePath, '/private/profile.jpg');
      expect(updated.currencyCode, 'GBP');
      expect(updated.dateFormat, 'yyyy-MM-dd');
      expect((users.get(user.id) as Map)['passwordHash'], oldHash);
      expect(UserModel.fromJson(users.get(user.id) as Map).currencyCode, 'GBP');
    },
  );

  test(
    'username uniqueness and validation are enforced on profile edits',
    () async {
      final first = await auth.register(
        username: 'profile_first',
        password: 'securepass123',
      );
      await auth.register(
        username: 'profile_second',
        password: 'securepass123',
      );

      await expectLater(
        auth.updateProfile(
          userId: first.id,
          username: 'profile_second',
          displayName: 'First',
        ),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        auth.updateProfile(
          userId: first.id,
          username: 'x',
          displayName: 'First',
        ),
        throwsA(isA<AuthException>()),
      );
    },
  );

  test(
    'password changes verify current password and retain only bcrypt hash',
    () async {
      final user = await auth.register(
        username: 'password_user',
        password: 'securepass123',
      );
      final originalHash = (users.get(user.id) as Map)['passwordHash'];

      await expectLater(
        auth.changePassword(
          userId: user.id,
          currentPassword: 'wrongpass123',
          newPassword: 'newsecure123',
        ),
        throwsA(isA<AuthException>()),
      );
      await auth.changePassword(
        userId: user.id,
        currentPassword: 'securepass123',
        newPassword: 'newsecure123',
      );
      final stored = users.get(user.id) as Map;
      expect(stored['passwordHash'], isNot(originalHash));
      expect(stored['passwordHash'], isNot('newsecure123'));
      expect(await auth.verifyPassword(user.id, 'newsecure123'), isTrue);
      expect(await auth.verifyPassword(user.id, 'securepass123'), isFalse);
    },
  );

  test(
    'account deletion removes only that account data and clears its session',
    () async {
      final first = await auth.register(
        username: 'delete_first',
        password: 'securepass123',
      );
      final second = await auth.register(
        username: 'keep_second',
        password: 'securepass123',
      );
      await auth.login(username: 'delete_first', password: 'securepass123');
      await categories.put('first-category', {
        'id': 'first-category',
        'userId': first.id,
      });
      await categories.put('second-category', {
        'id': 'second-category',
        'userId': second.id,
      });
      await transactions.put('first-tx', {
        'id': 'first-tx',
        'userId': first.id,
      });
      await transactions.put('second-tx', {
        'id': 'second-tx',
        'userId': second.id,
      });

      await auth.deleteAccountAndLocalData(first.id);

      expect(users.containsKey(first.id), isFalse);
      expect(users.containsKey(second.id), isTrue);
      expect(categories.containsKey('first-category'), isFalse);
      expect(categories.containsKey('second-category'), isTrue);
      expect(transactions.containsKey('first-tx'), isFalse);
      expect(transactions.containsKey('second-tx'), isTrue);
      expect(session.userId, isNull);
    },
  );

  test('currency preference changes display only and date patterns do not alter dates', () {
    const storedMinorUnits = 123456;
    CurrencyFormatter.configure(code: 'GBP', locale: 'en_GB');
    expect(CurrencyFormatter.format(storedMinorUnits / 100), '£1,234.56');
    expect(storedMinorUnits, 123456);
    expect(CurrencyFormatter.parseMinorUnits('1,234.56'), storedMinorUnits);

    UserDateFormatter.configure('yyyy-MM-dd');
    expect(UserDateFormatter.format(DateTime(2026, 11, 13)), '2026-11-13');
    UserDateFormatter.configure('MM/dd/yyyy');
    expect(UserDateFormatter.format(DateTime(2026, 11, 13)), '11/13/2026');
    CurrencyFormatter.configure(code: 'INR', locale: 'en_IN');
    UserDateFormatter.configure('dd/MM/yyyy');
  });

  test('legacy user records load defaults for newly added settings', () {
    final user = UserModel.fromJson({
      'id': 'legacy',
      'username': 'legacy_user',
      'displayName': 'Legacy User',
      'createdAt': DateTime(2024).toIso8601String(),
    });
    expect(user.currencyCode, 'INR');
    expect(user.dateFormat, 'dd/MM/yyyy');
    expect(user.numberFormat, 'en_IN');
    expect(user.languageCode, 'en');
    expect(user.themeMode, 'system');
  });

  test('app lock stores only bcrypt PIN hashes and isolates users', () async {
    final secureValues = <String, String>{};
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      secureValues,
    );
    final service = AppLockService(userId: 'secure-user');
    final otherUser = AppLockService(userId: 'other-secure-user');

    expect(await service.hasPin, isFalse);
    await expectLater(service.setPin('123'), throwsA(isA<FormatException>()));
    await service.setPin('123456');
    expect(secureValues.values.single, isNot('123456'));
    await service.enable();
    expect(await service.isEnabled, isTrue);
    expect(await service.verifyPin('123456'), isTrue);
    expect(await service.verifyPin('000000'), isFalse);
    expect(await otherUser.isEnabled, isFalse);
    expect(await otherUser.hasPin, isFalse);

    await service.disable();
    expect(await service.isEnabled, isFalse);
    expect(await service.hasPin, isFalse);
  });

  test('unavailable biometric plugin reports unsupported safely', () async {
    expect(
      await AppLockService(userId: 'biometric-user')
          .canAuthenticateBiometrics(),
      isFalse,
    );
  });

  test('appearance mode changes immediately and persists', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        themeModeProvider.overrideWith(
          () => ThemeModeController(ThemeMode.system),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.system);
    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.light);
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(
      (await SharedPreferences.getInstance()).getString('theme_mode'),
      'light',
    );
    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(
      (await SharedPreferences.getInstance()).getString('theme_mode'),
      'dark',
    );
    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.system);
    expect(
      (await SharedPreferences.getInstance()).getString('theme_mode'),
      'system',
    );
  });

  test(
    'profile image removal deletes owned files and tolerates missing files',
    () async {
      final image = File('${directory.path}/avatar.jpg');
      await image.writeAsBytes([1, 2, 3]);
      final imageService = ProfileImageService();
      await imageService.remove(image.path);
      expect(await image.exists(), isFalse);
      await imageService.remove(image.path);
      await imageService.remove(null);
      await imageService.remove('data:image/png;base64,AAAA');
    },
  );

  testWidgets(
    'EditProfileScreen updates full name and username via AuthController',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
        <String, String>{},
      );
      final user = await tester.runAsync(
        () => auth.register(username: 'old_name', password: 'securepass123'),
      );
      await tester.runAsync(
        () => auth.login(username: 'old_name', password: 'securepass123'),
      );

      final fakeController = _TestAuthController(
        initialUser: user!,
        repo: auth,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            authProvider.overrideWith(() => fakeController),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const EditProfileScreen(),
                      ),
                    ),
                    child: const Text('Open Edit'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Edit'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Deekshith Updated',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'deekshith.new',
      );
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(fakeController.lastSavedDisplayName, 'Deekshith Updated');
      expect(fakeController.lastSavedUsername, 'deekshith.new');
      expect(find.text('Open Edit'), findsOneWidget);
    },
  );

  testWidgets(
    'ChangePasswordScreen validates and submits password change via AuthController',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final user = UserModel(
        id: 'pw-user-1',
        username: 'pw_widget',
        displayName: 'PW User',
        createdAt: DateTime(2026),
      );
      final fakeController = _TestAuthController(
        initialUser: user,
        repo: auth,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(() => fakeController)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ChangePasswordScreen(),
                      ),
                    ),
                    child: const Text('Open PW'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open PW'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current password'),
        'OldPassword1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        'NewPassword2',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        'NewPassword2',
      );
      await tester.ensureVisible(find.text('Update password'));
      await tester.tap(find.text('Update password'));
      await tester.pumpAndSettle();

      expect(fakeController.lastChangedCurrentPassword, 'OldPassword1');
      expect(fakeController.lastChangedNewPassword, 'NewPassword2');
      expect(find.text('Open PW'), findsOneWidget);
    },
  );

  testWidgets(
    'SecuritySettingsScreen validates PIN dialog, locks app, and AppLockOverlay unlocks with valid PIN',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final secureValues = <String, String>{};
      FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
        secureValues,
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: SecuritySettingsScreen(userId: 'lock-user-1'),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      // Enable app lock opens PIN dialog
      await tester.tap(find.text('Enable app lock'));
      await tester.pumpAndSettle();
      expect(find.text('Set a six-digit PIN'), findsOneWidget);

      // Invalid short PIN shows error inline without closing dialog
      await tester.enterText(
        find.widgetWithText(TextField, 'New 6-digit PIN'),
        '123',
      );
      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a 6-digit numeric PIN.'), findsOneWidget);
      expect(find.text('Set a six-digit PIN'), findsOneWidget);

      // Valid matching 6-digit PIN enables lock
      await tester.enterText(
        find.widgetWithText(TextField, 'New 6-digit PIN'),
        '123456',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm 6-digit PIN'),
        '123456',
      );
      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();

      expect(container.read(appLockProvider).isEnabled, isTrue);
      expect(find.text('Lock app now'), findsOneWidget);

      // Lock app now triggers locked state
      await tester.tap(find.text('Lock app now'));
      await tester.pump();
      expect(container.read(appLockProvider).isLocked, isTrue);

      // AppLockOverlay rejects wrong PIN and unlocks on 123456
      var unlockedCallbackFired = false;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: AppLockOverlay(
                      userId: 'lock-user-1',
                      onUnlocked: () => unlockedCallbackFired = true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Six-digit PIN'),
        '000000',
      );
      await tester.pumpAndSettle();
      expect(container.read(appLockProvider).isLocked, isTrue);
      expect(unlockedCallbackFired, isFalse);

      await tester.enterText(
        find.widgetWithText(TextField, 'Six-digit PIN'),
        '123456',
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(container.read(appLockProvider).isLocked, isFalse);
      expect(unlockedCallbackFired, isTrue);
    },
  );

  testWidgets(
    'AppearanceSettingsScreen and CurrencySettingsScreen use dark-mode tints for readable text in dark mode',
    (tester) async {
      final user = UserModel(
        id: 'dark-pref-1',
        username: 'dark_user',
        displayName: 'Dark User',
        createdAt: DateTime(2026),
      );
      final fakeController = _TestAuthController(
        initialUser: user,
        repo: auth,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(() => fakeController)],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const AppearanceSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final selectedCard = tester.widget<GlassCard>(
        find.ancestor(
          of: find.text('System default'),
          matching: find.byType(GlassCard),
        ),
      );
      expect(selectedCard.tint, AppColors.darkSavingsTint);
      final label = tester.widget<Text>(find.text('System default'));
      expect(label.style?.color, AppColors.darkTextPrimary);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(() => fakeController)],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const CurrencySettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final avatar = tester.widget<CircleAvatar>(
        find.byType(CircleAvatar).first,
      );
      expect(avatar.backgroundColor, AppColors.darkBalanceTint);
      expect(avatar.foregroundColor, AppColors.darkIceBlue);
    },
  );
}

class _TestAuthController extends AuthController {
  _TestAuthController({required this.initialUser, required this.repo});

  final UserModel initialUser;
  final AuthRepository repo;
  String? lastSavedDisplayName;
  String? lastSavedUsername;
  String? lastChangedCurrentPassword;
  String? lastChangedNewPassword;

  @override
  Future<UserModel?> build() async => initialUser;

  @override
  Future<UserModel> updateProfile({
    required String username,
    required String displayName,
    String? profileImagePath,
    bool clearProfileImagePath = false,
    String? currencyCode,
    String? dateFormat,
    String? numberFormat,
    String? languageCode,
    String? themeMode,
  }) async {
    lastSavedUsername = username.trim();
    lastSavedDisplayName = displayName.trim();
    final updated = initialUser.copyWith(
      username: lastSavedUsername,
      displayName: lastSavedDisplayName,
      profileImagePath: profileImagePath,
      clearProfileImagePath: clearProfileImagePath,
    );
    state = AsyncData(updated);
    return updated;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    lastChangedCurrentPassword = currentPassword;
    lastChangedNewPassword = newPassword;
  }
}
