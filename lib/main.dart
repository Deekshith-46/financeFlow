import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_strings.dart';
import 'core/providers/theme_mode_provider.dart';
import 'core/services/database_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/profile/providers/app_lock_provider.dart';
import 'features/profile/screens/profile_screens.dart';
import 'features/shell/screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final preferences = await SharedPreferences.getInstance();
  final storedTheme = preferences.getString(AppStrings.preferenceThemeMode);
  final initialTheme = ThemeMode.values.firstWhere(
    (mode) => mode.name == storedTheme,
    orElse: () => ThemeMode.system,
  );

  Object? initializationError;
  try {
    await DatabaseService.initialize();
  } on Object catch (error) {
    initializationError = error;
  }

  runApp(
    ProviderScope(
      overrides: [
        themeModeProvider.overrideWith(() => ThemeModeController(initialTheme)),
      ],
      child: FinanceFlowApp(initializationError: initializationError),
    ),
  );
}

/// Inherited marker indicating a top-level [AppLockGate] is already wrapping
/// the route tree so nested shells do not mount a duplicate lock overlay.
class FinoraAppLockScope extends InheritedWidget {
  const FinoraAppLockScope({required super.child, super.key});

  static bool isWrapped(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FinoraAppLockScope>() != null;

  @override
  bool updateShouldNotify(FinoraAppLockScope oldWidget) => false;
}

class FinanceFlowApp extends ConsumerStatefulWidget {
  const FinanceFlowApp({super.key, this.initializationError});

  final Object? initializationError;

  @override
  ConsumerState<FinanceFlowApp> createState() => _FinanceFlowAppState();
}

class _FinanceFlowAppState extends ConsumerState<FinanceFlowApp>
    with WidgetsBindingObserver {
  String? _syncedUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(appLockProvider.notifier).onAppBackgrounded();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).asData?.value;
    if (user?.id != _syncedUserId) {
      _syncedUserId = user?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(appLockProvider.notifier).syncForUser(user?.id);
        }
      });
    }

    final lockController = ref.watch(appLockProvider);

    return FinoraAppLockScope(
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ref.watch(themeModeProvider),
        themeAnimationDuration: AppTheme.medium,
        builder: (context, child) {
          return Stack(
            children: [
              ?child,
              if (user != null && lockController.isLocked)
                Positioned.fill(
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (_) => AppLockOverlay(
                          userId: user.id,
                          onUnlocked: () {},
                          onLogout: () async {
                            await ref
                                .read(appLockProvider.notifier)
                                .syncForUser(null);
                            await ref.read(authProvider.notifier).logout();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
        home: AuthGate(initializationError: widget.initializationError),
      ),
    );
  }
}
