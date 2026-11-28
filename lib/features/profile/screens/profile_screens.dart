// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/theme_mode_provider.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/sync_coordinator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/finora_backdrop.dart';
import '../../analytics/screens/financial_report_screen.dart';
import '../../auth/providers/auth_provider.dart';
import '../../sync/providers/sync_provider.dart';
import '../../sync/services/legacy_migration_service.dart';
import '../providers/app_lock_provider.dart';
import '../services/app_lock_service.dart';
import '../services/profile_image_service.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({required this.onLogout, super.key});
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) return const Center(child: CircularProgressIndicator());
    final syncCoordinator = user.cloudAccount
        ? ref.watch(syncCoordinatorProvider)
        : null;
    final migrationService = user.cloudAccount && DatabaseService.isInitialized
        ? LegacyMigrationService(
            usersBox: DatabaseService.users,
            categoriesBox: DatabaseService.categories,
            transactionsBox: DatabaseService.transactions,
            queue: ref.watch(syncQueueServiceProvider),
            authRepository: ref.watch(authRepositoryProvider),
          )
        : null;
    final migrationSummary = migrationService?.preview(user);
    final created = UserDateFormatter.format(user.createdAt.toLocal());
    final theme  = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          46 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 0),
            child: Text('Profile & Settings',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          ),
          const SizedBox(height: 16),
          GlassCard(
            tint: isDark ? AppColors.darkSavingsTint : AppColors.savingsTint,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                ProfileAvatar(user: user, radius: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.displayName,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                      Text('@${user.username}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                      Text('Since $created',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Edit profile',
                  onPressed: () => _push(context, const EditProfileScreen()),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (user.cloudAccount && syncCoordinator != null)
            AnimatedBuilder(
              animation: syncCoordinator,
              builder: (context, _) => GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                child: Row(
                  children: [
                    Icon(_syncIcon(syncCoordinator.status),
                        color: _syncColor(syncCoordinator.status), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_syncLabel(syncCoordinator.status,
                              syncCoordinator.pendingCount),
                            style: theme.textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                          if (syncCoordinator.lastError != null)
                            Text('Changes saved locally; retry when connected.',
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: syncCoordinator.isRunning
                          ? null
                          : syncCoordinator.status == 'conflict'
                          ? () => _push(context, SyncConflictsScreen(
                              userId: user.id, coordinator: syncCoordinator))
                          : syncCoordinator.syncNow,
                      icon: syncCoordinator.isRunning
                          ? const SizedBox.square(dimension: 15,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(syncCoordinator.status == 'conflict'
                          ? 'Resolve' : 'Sync now'),
                    ),
                  ],
                ),
              ),
            )
          else
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.balance.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.phone_android_rounded,
                        color: AppColors.balance, size: 18),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: Text(
                    'Local-only account. Records are stored on this device only.')),
                ],
              ),
            ),
          if (migrationSummary != null && syncCoordinator != null) ...[
            const SizedBox(height: 8),
            GlassCard(
              onTap: () => _push(context, LegacyMigrationScreen(
                cloudUser: user, summary: migrationSummary,
                migrationService: migrationService!,
                onSync: syncCoordinator.syncNow,
              )),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              child: const Row(
                children: [
                  Icon(Icons.move_to_inbox_outlined, color: AppColors.balance),
                  SizedBox(width: 10),
                  Expanded(child: Text(
                    'Local records found. Review before associating with this account.')),
                  Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          _group(context, 'MY ACCOUNT', [
            _item(context, Icons.badge_outlined, 'Personal information',
                'Name, username and photo',
                () => _push(context, const EditProfileScreen())),
            _item(context, Icons.lock_outline_rounded, 'Change password',
                'Update your sign-in password',
                () => _push(context, const ChangePasswordScreen())),
          ]),
          _group(context, 'PREFERENCES', [
            _item(context, Icons.currency_exchange_rounded, 'Currency',
                '${user.currencyCode} - ${_currencySymbol(user.currencyCode)}',
                () => _push(context, const CurrencySettingsScreen())),
            _item(context, Icons.palette_outlined, 'Appearance',
                'Light, dark or system theme',
                () => _push(context, const AppearanceSettingsScreen())),
            _item(context, Icons.language_rounded, 'Language & region',
                'English - ${user.dateFormat}',
                () => _push(context, const RegionalSettingsScreen())),
          ]),
          _group(context, 'SECURITY', [
            _item(context, Icons.phonelink_lock_rounded, 'App lock',
                'Optional PIN and biometrics',
                () => _push(context, SecuritySettingsScreen(userId: user.id))),
            _item(context, Icons.privacy_tip_outlined, 'Privacy',
                'Local storage and data controls',
                () => _push(context, const PrivacySettingsScreen())),
            _item(context, Icons.devices_rounded, 'Session management',
                'One active local session on this device',
                () => _push(context, SessionManagementScreen(onLogout: onLogout))),
          ]),
          _group(context, 'DATA', [
            _item(context, Icons.file_download_outlined, 'Export data',
                'Create PDF or CSV reports',
                () => _push(context, const FinancialReportScreen())),
            _item(context, Icons.storage_rounded, 'Storage information',
                'Record counts and backup status',
                () => _push(context, const DataManagementScreen())),
          ]),
          _group(context, 'ABOUT', [
            _item(context, Icons.info_outline_rounded, 'About Finora',
                'App version and details',
                () => _push(context, const AboutFinoraScreen())),
          ]),
          _group(context, 'ACCOUNT', [
            _item(context, Icons.logout_rounded, 'Log out',
                'Financial data remains on this device',
                () => _confirmLogout(context, onLogout)),
            _item(context, Icons.delete_forever_outlined,
                'Delete account and local data',
                'Permanently remove this account records',
                () => _confirmDelete(context, ref, user)),
          ]),
        ],
      ),
    );
  }

  static String _currencySymbol(String code) => CurrencyFormatter
      .supportedCurrencies
      .firstWhere(
        (item) => item.$1 == code,
        orElse: () => CurrencyFormatter.supportedCurrencies.first,
      )
      .$3;

  static String _syncLabel(String status, int pendingCount) => switch (status) {
    'syncing' => 'Syncing',
    'offline' =>
      pendingCount > 0 ? 'Offline · $pendingCount pending' : 'Offline',
    'failed' =>
      pendingCount > 0 ? 'Sync failed · $pendingCount pending' : 'Sync failed',
    'conflict' => 'Conflict detected · review required',
    'pending' => '$pendingCount pending changes',
    _ => 'Synced',
  };

  static IconData _syncIcon(String status) => switch (status) {
    'syncing' => Icons.sync_rounded,
    'offline' => Icons.cloud_off_rounded,
    'failed' => Icons.sync_problem_rounded,
    'conflict' => Icons.warning_amber_rounded,
    'pending' => Icons.cloud_upload_outlined,
    _ => Icons.cloud_done_rounded,
  };

  static Color _syncColor(String status) => switch (status) {
    'failed' || 'conflict' => AppColors.error,
    'offline' || 'pending' => AppColors.warning,
    'syncing' => AppColors.balance,
    _ => AppColors.success,
  };

  static void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  static Widget _group(
    BuildContext context,
    String title,
    List<Widget> items,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color      : AppColors.primaryCoral,
              fontWeight : FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                items[i],
                if (i < items.length - 1)
                  const Divider(height: 1, indent: 54, endIndent: 14),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  static Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final isDelete = title.startsWith('Delete');
    final iconColor = isDelete ? AppColors.error : AppColors.primaryCoral;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color       : iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(title,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle,
        style: Theme.of(context).textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right_rounded, size: 18),
      onTap: onTap,
    );
  }

  static Future<void> _confirmLogout(
    BuildContext context,
    Future<void> Function() logout,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'Are you sure you want to log out? Your financial records and preferences will remain on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true) await logout();
  }

  static Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.error),
        title: const Text('Delete local account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This action will permanently delete your local account and financial records from this device. Other local accounts will not be deleted.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      passwordController.dispose();
      return;
    }
    try {
      final valid = await ref
          .read(authProvider.notifier)
          .verifyPassword(passwordController.text);
      if (!valid) throw StateError('Current password is incorrect.');
      final imagePath = user.profileImagePath;
      await ref.read(authProvider.notifier).deleteAccount();
      await ref.read(syncQueueServiceProvider).clearUser(user.id);
      await ProfileImageService().remove(imagePath);
      await AppLockService(userId: user.id).disable();
      final preferences = await SharedPreferences.getInstance();
      const rememberedUsernameKey = 'financeflow_remembered_username';
      if (preferences.getString(rememberedUsernameKey)?.toLowerCase() ==
          user.username.toLowerCase()) {
        await preferences.remove(rememberedUsernameKey);
      }
      await ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);
      CurrencyFormatter.configure(code: 'INR', locale: 'en_IN');
      UserDateFormatter.configure('dd/MM/yyyy');
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      passwordController.dispose();
    }
  }
}

ImageProvider? _profileImageProvider(String? path) {
  if (path == null || path.isEmpty) return null;
  if (path.startsWith('data:image/')) {
    final comma = path.indexOf(',');
    if (comma != -1) {
      try {
        return MemoryImage(base64Decode(path.substring(comma + 1)));
      } on Object {
        return null;
      }
    }
  }
  if (path.startsWith('http://') ||
      path.startsWith('https://') ||
      path.startsWith('blob:')) {
    return NetworkImage(path);
  }
  if (!kIsWeb && File(path).existsSync()) {
    return FileImage(File(path));
  }
  return null;
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({required this.user, required this.radius, super.key});
  final UserModel user;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageProvider = _profileImageProvider(user.profileImagePath);
    if (imageProvider != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: imageProvider,
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor:
          isDark ? AppColors.darkSavingsTint : AppColors.savingsTint,
      foregroundColor: isDark ? AppColors.darkViolet : AppColors.savings,
      child: Text(
        user.displayName.isEmpty ? '?' : user.displayName[0].toUpperCase(),
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: radius * .62),
      ),
    );
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  String? _photoPath;
  String? _originalPhotoPath;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).asData?.value;
    _name = TextEditingController(text: user?.displayName ?? '');
    _username = TextEditingController(text: user?.username ?? '');
    _photoPath = _originalPhotoPath = user?.profileImagePath;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _choose(ImageSource source) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    try {
      final path = await ProfileImageService().pickAndCrop(
        source: source,
        userId: user.id,
      );
      if (path != null && mounted) {
        setState(() {
          _photoPath = path;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select photo: $error')),
        );
    }
  }

  Future<void> _photoActions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _choose(ImageSource.gallery);
              },
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(context);
                  _choose(ImageSource.camera);
                },
              ),
            if (_photoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Remove photo'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _photoPath = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .updateProfile(
            username: _username.text,
            displayName: _name.text,
            profileImagePath: _photoPath,
            clearProfileImagePath: _photoPath == null,
          );
      if (_originalPhotoPath != null && _originalPhotoPath != _photoPath)
        await ProfileImageService().remove(_originalPhotoPath);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated.')));
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        final msg = error.toString();
        setState(() => _error = msg);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final previewImage = _profileImageProvider(_photoPath);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (isDark
                                ? AppColors.darkViolet
                                : AppColors.savings)
                            .withValues(alpha: 0.35),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 54,
                      backgroundColor: isDark
                          ? AppColors.darkSavingsTint
                          : AppColors.savingsTint,
                      foregroundColor:
                          isDark ? AppColors.darkViolet : AppColors.savings,
                      backgroundImage: previewImage,
                      child: previewImage == null
                          ? Text(
                              _name.text.trim().isEmpty
                                  ? '?'
                                  : _name.text.trim()[0].toUpperCase(),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.darkViolet
                                    : AppColors.savings,
                              ),
                            )
                          : null,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filledTonal(
                      tooltip: 'Change photo',
                      onPressed: _saving ? null : _photoActions,
                      icon: const Icon(Icons.photo_camera_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            GlassCard(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    TextFormField(
                      controller: _name,
                      maxLength: 60,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Enter your name.'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _username,
                      maxLength: 24,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
                      ),
                      validator: (value) {
                        final name = value?.trim() ?? '';
                        if (!RegExp(r'^[a-zA-Z0-9_.]{3,24}$').hasMatch(name))
                          return 'Use 3–24 letters, numbers, dots or underscores.';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.savingsTint,
                          foregroundColor: isDark
                              ? AppColors.darkViolet
                              : AppColors.savings,
                          side: BorderSide(
                            color: (isDark
                                    ? AppColors.darkViolet
                                    : AppColors.savings)
                                .withValues(alpha: 0.40),
                          ),
                        ),
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: isDark
                                      ? AppColors.darkViolet
                                      : AppColors.savings,
                                ),
                              )
                            : const Text('Save changes'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _showCurrent = false;
  bool _showNext = false;
  bool _showConfirm = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password changed.')));
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        final msg = error.toString();
        setState(() => _error = msg);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.darkViolet : AppColors.savings;

    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    TextFormField(
                      controller: _current,
                      obscureText: !_showCurrent,
                      decoration: InputDecoration(
                        labelText: 'Current password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _showCurrent ? 'Hide' : 'Show',
                          icon: Icon(
                            _showCurrent
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _showCurrent = !_showCurrent),
                        ),
                      ),
                      validator: (v) => v == null || v.isEmpty
                          ? 'Enter your current password.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _next,
                      obscureText: !_showNext,
                      decoration: InputDecoration(
                        labelText: 'New password',
                        prefixIcon: const Icon(Icons.password_rounded),
                        suffixIcon: IconButton(
                          tooltip: _showNext ? 'Hide' : 'Show',
                          icon: Icon(
                            _showNext
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _showNext = !_showNext),
                        ),
                      ),
                      validator: (v) {
                        final p = v ?? '';
                        if (p.length < 8 ||
                            utf8.encode(p).length > 72 ||
                            !RegExp(r'[A-Za-z]').hasMatch(p) ||
                            !RegExp(r'\d').hasMatch(p))
                          return 'Use 8–72 bytes with a letter and a number.';
                        if (p == _current.text)
                          return 'New password must differ from current password.';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirm,
                      obscureText: !_showConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm new password',
                        prefixIcon: const Icon(Icons.verified_user_outlined),
                        suffixIcon: IconButton(
                          tooltip: _showConfirm ? 'Hide' : 'Show',
                          icon: Icon(
                            _showConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _showConfirm = !_showConfirm),
                        ),
                      ),
                      validator: (v) =>
                          v != _next.text ? 'Passwords do not match.' : null,
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.savingsTint,
                          foregroundColor: accent,
                          side: BorderSide(
                            color: accent.withValues(alpha: 0.40),
                          ),
                        ),
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: accent,
                                ),
                              )
                            : const Text('Update password'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CurrencySettingsScreen extends ConsumerStatefulWidget {
  const CurrencySettingsScreen({super.key});
  @override
  ConsumerState<CurrencySettingsScreen> createState() =>
      _CurrencySettingsScreenState();
}

class _CurrencySettingsScreenState
    extends ConsumerState<CurrencySettingsScreen> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.darkIceBlue : AppColors.balance;
    final items = CurrencyFormatter.supportedCurrencies
        .where(
          (item) => '${item.$1} ${item.$2} ${item.$3}'.toLowerCase().contains(
            _query.toLowerCase(),
          ),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Currency')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const GlassCard(
              child: Text(
                'Changing currency updates display preference only. Existing stored values are not converted; FINORA currently treats all records as one global currency.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search currency',
              ),
            ),
            const SizedBox(height: 10),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: GlassCard(
                  tint: item.$1 == user.currencyCode ? tokens.balanceTint : null,
                  onTap: () async {
                    await ref
                        .read(authProvider.notifier)
                        .updateProfile(
                          username: user.username,
                          displayName: user.displayName,
                          currencyCode: item.$1,
                          numberFormat: item.$4,
                        );
                    CurrencyFormatter.configure(code: item.$1, locale: item.$4);
                    if (context.mounted) Navigator.pop(context);
                  },
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: tokens.balanceTint,
                        foregroundColor: accent,
                        child: Text(
                          item.$3,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              item.$1,
                              style: TextStyle(color: tokens.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (item.$1 == user.currencyCode)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final user = ref.watch(authProvider).asData?.value;
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final selectedAccent = isDark ? AppColors.darkViolet : AppColors.savings;
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final option in [
              (ThemeMode.light, 'Light mode', Icons.light_mode_rounded),
              (ThemeMode.dark, 'Dark mode', Icons.dark_mode_rounded),
              (
                ThemeMode.system,
                'System default',
                Icons.settings_suggest_rounded,
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  tint: option.$1 == mode ? tokens.savingsTint : null,
                  onTap: () async {
                    await ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(option.$1);
                    if (user != null)
                      await ref
                          .read(authProvider.notifier)
                          .updateProfile(
                            username: user.username,
                            displayName: user.displayName,
                            themeMode: option.$1.name,
                          );
                  },
                  child: Row(
                    children: [
                      Icon(
                        option.$3,
                        color: option.$1 == mode
                            ? selectedAccent
                            : AppColors.primaryCoral,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          option.$2,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (option.$1 == mode)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ),
              ),
            GlassCard(
              child: Text(
                'Theme changes apply immediately and are saved on this device and account.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RegionalSettingsScreen extends ConsumerWidget {
  const RegionalSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Language & region')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const GlassCard(
              child: Text(
                'English is the only fully supported language currently. Additional languages will be enabled once all app strings are translated.',
              ),
            ),
            const SizedBox(height: 12),
            for (final pattern in UserDateFormatter.supportedFormats)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  onTap: () async {
                    await ref
                        .read(authProvider.notifier)
                        .updateProfile(
                          username: user.username,
                          displayName: user.displayName,
                          dateFormat: pattern,
                        );
                    UserDateFormatter.configure(pattern);
                  },
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: AppColors.balance,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('$pattern  ·  ${_dateExample(pattern)}'),
                      ),
                      if (user.dateFormat == pattern)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            for (final locale in ['en_IN', 'en_US', 'en_GB', 'de_DE'])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  onTap: () async {
                    await ref
                        .read(authProvider.notifier)
                        .updateProfile(
                          username: user.username,
                          displayName: user.displayName,
                          numberFormat: locale,
                        );
                    CurrencyFormatter.configure(
                      code: user.currencyCode,
                      locale: locale,
                    );
                  },
                  child: Row(
                    children: [
                      const Icon(
                        Icons.format_list_numbered_rounded,
                        color: AppColors.balance,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Number format · $locale')),
                      if (user.numberFormat == locale)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _dateExample(String pattern) => UserDateFormatter.format(
    DateTime(2026, 11, 13),
    overridePattern: pattern,
  );
}

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({required this.userId, super.key});
  final String userId;
  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ref
        .read(appLockProvider.notifier)
        .syncForUser(widget.userId, lockIfEnabled: false);
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _setPin() async {
    final confirmedPin = await showDialog<String>(
      context: context,
      builder: (_) => const _PinSetupDialog(),
    );
    if (confirmedPin == null) return;
    try {
      await ref.read(appLockProvider.notifier).setPinAndEnable(confirmedPin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App lock PIN saved and enabled.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final enabled = lock.isEnabled;
    final biometric = lock.biometricEnabled;
    final available = lock.biometricAvailable;

    return Scaffold(
      appBar: AppBar(title: const Text('Security & privacy')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : FinoraBackdrop(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  GlassCard(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Enable app lock'),
                          subtitle: Text(
                            enabled
                                ? 'Lock when Finora enters the background'
                                : 'Set a 6-digit PIN to protect financial screens',
                          ),
                          value: enabled,
                          onChanged: (value) async {
                            if (value) {
                              await _setPin();
                            } else {
                              final messenger = ScaffoldMessenger.of(context);
                              await ref.read(appLockProvider.notifier).disable();
                              if (mounted) {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('App lock disabled.'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                        if (enabled) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.pin_rounded),
                            title: const Text('Change PIN'),
                            subtitle: const Text('6-digit PIN active'),
                            onTap: _setPin,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.lock_outline_rounded),
                            title: const Text('Lock app now'),
                            subtitle: const Text(
                              'Test or immediately lock Finora',
                            ),
                            onTap: () =>
                                ref.read(appLockProvider.notifier).lockNow(),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            title: const Text('Biometric unlock'),
                            subtitle: Text(
                              available
                                  ? 'Use device biometrics with PIN fallback'
                                  : 'No enrolled biometric available on this device',
                            ),
                            value: biometric && available,
                            onChanged: !available
                                ? null
                                : (value) => ref
                                      .read(appLockProvider.notifier)
                                      .toggleBiometric(value),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const GlassCard(
                    child: Text(
                      'PIN hashes are stored securely on this device. App lock activates on startup, when Finora is backgrounded, or when you tap Lock app now.',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class PrivacySettingsScreen extends StatelessWidget {
  const PrivacySettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy')),
    body: FinoraBackdrop(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          GlassCard(
            child: ListTile(
              leading: Icon(Icons.phone_android_rounded),
              title: Text('Stored on this device'),
              subtitle: Text(
                'FINORA currently stores accounts, categories and financial records locally in the app database.',
              ),
            ),
          ),
          SizedBox(height: 10),
          GlassCard(
            child: ListTile(
              leading: Icon(Icons.cloud_off_rounded),
              title: Text('No cloud sync'),
              subtitle: Text(
                'There is no cloud account service or remote backup configured. Do not assume records are synced or recoverable elsewhere.',
              ),
            ),
          ),
          SizedBox(height: 10),
          GlassCard(
            child: ListTile(
              leading: Icon(Icons.delete_outline_rounded),
              title: Text('Deletion'),
              subtitle: Text(
                'Delete Account and Local Data removes only the signed-in user and associated records on this device.',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class SessionManagementScreen extends StatelessWidget {
  const SessionManagementScreen({required this.onLogout, super.key});
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Session management')),
    body: FinoraBackdrop(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const GlassCard(
            child: ListTile(
              leading: Icon(Icons.phone_android_rounded),
              title: Text('Current device session'),
              subtitle: Text(
                'FINORA stores one active local session ID in secure device storage. There are no remote sessions or cloud sign-ins to revoke.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            onTap: () => ProfileScreen._confirmLogout(context, onLogout),
            child: const ListTile(
              leading: Icon(Icons.logout_rounded),
              title: Text('Log out of this device'),
              subtitle: Text('Your local financial records will be preserved.'),
              trailing: Icon(Icons.chevron_right_rounded),
            ),
          ),
        ],
      ),
    ),
  );
}

class DataManagementScreen extends ConsumerWidget {
  const DataManagementScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final transactions = DatabaseService.transactions.values
        .whereType<Map>()
        .where((entry) => entry['userId'] == user.id)
        .toList();
    final categories = DatabaseService.categories.values
        .whereType<Map>()
        .where((entry) => entry['userId'] == user.id)
        .length;
    final incomes = transactions
        .where((entry) => (entry['type'] ?? 'income') == 'income')
        .length;
    final expenses = transactions.length - incomes;
    return Scaffold(
      appBar: AppBar(title: const Text('Data management')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              child: Column(
                children: [
                  _countRow(context, 'Total transactions', transactions.length),
                  _countRow(context, 'Income transactions', incomes),
                  _countRow(context, 'Expense transactions', expenses),
                  _countRow(context, 'Categories', categories),
                  _countRow(
                    context,
                    'Database records',
                    transactions.length + categories + 1,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const GlassCard(
              child: Text(
                'Exact database file size is not exposed by the current Hive service. Backup and restore are not implemented yet; this section is reserved for a future release.',
              ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const FinancialReportScreen(),
                ),
              ),
              child: const ListTile(
                leading: Icon(Icons.file_download_outlined),
                title: Text('Export PDF or CSV'),
                subtitle: Text('Generate reports from saved records'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _countRow(BuildContext context, String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          '$value',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class SyncConflictsScreen extends StatefulWidget {
  const SyncConflictsScreen({
    required this.userId,
    required this.coordinator,
    super.key,
  });

  final String userId;
  final SyncCoordinator coordinator;

  @override
  State<SyncConflictsScreen> createState() => _SyncConflictsScreenState();
}

class _SyncConflictsScreenState extends State<SyncConflictsScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sync conflicts')),
    body: FinoraBackdrop(
      child: AnimatedBuilder(
        animation: widget.coordinator,
        builder: (context, _) {
          final conflicts = widget.coordinator.conflictsForUser(widget.userId);
          if (conflicts.isEmpty) {
            return const Center(child: Text('No unresolved conflicts.'));
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const GlassCard(
                child: Text(
                  'The same record changed on more than one device. Choose which version to keep; Finora will not silently overwrite either change.',
                ),
              ),
              const SizedBox(height: 12),
              for (final conflict in conflicts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${conflict['entityType']} · ${conflict['clientId']}',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          conflict['message']?.toString() ??
                              'A newer server version is available.',
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () =>
                                  _resolve(conflict, keepLocal: false),
                              child: const Text('Use cloud version'),
                            ),
                            FilledButton.tonal(
                              onPressed: conflict['serverData'] is Map
                                  ? () => _resolve(conflict, keepLocal: true)
                                  : null,
                              child: const Text('Keep this device version'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Future<void> _resolve(
    Map<String, Object?> conflict, {
    required bool keepLocal,
  }) async {
    final operationId = conflict['operationId']?.toString();
    if (operationId == null) return;
    await widget.coordinator.resolveConflict(
      userId: widget.userId,
      operationId: operationId,
      keepLocal: keepLocal,
    );
  }
}

class LegacyMigrationScreen extends ConsumerStatefulWidget {
  const LegacyMigrationScreen({
    required this.cloudUser,
    required this.summary,
    required this.migrationService,
    required this.onSync,
    super.key,
  });

  final UserModel cloudUser;
  final LegacyMigrationSummary summary;
  final LegacyMigrationService migrationService;
  final Future<void> Function() onSync;

  @override
  ConsumerState<LegacyMigrationScreen> createState() =>
      _LegacyMigrationScreenState();
}

class _LegacyMigrationScreenState extends ConsumerState<LegacyMigrationScreen> {
  final _passwordController = TextEditingController();
  bool _running = false;
  String? _result;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _migrate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.cloud_upload_outlined),
        title: const Text('Associate and upload these records?'),
        content: const Text(
          'This will associate the matching local account records with your signed-in cloud account and queue them for upload. Existing records are not changed until you confirm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _running = true;
      _result = null;
    });
    try {
      await widget.migrationService.migrate(
        cloudUser: widget.cloudUser,
        summary: widget.summary,
        localPassword: _passwordController.text,
      );
      await widget.onSync();
      final pending = ref
          .read(syncQueueServiceProvider)
          .pendingCount(widget.cloudUser.id);
      if (pending > 0) {
        setState(() {
          _result =
              '$pending operations remain queued. Local records are preserved and will retry when the server is available.';
        });
      } else {
        final cloudStatus = await ref
            .read(finoraApiServiceProvider)
            .getSyncStatus();
        final counts = cloudStatus['recordCounts'] as Map<String, dynamic>?;
        final verified =
            counts != null &&
            (counts['incomeTransactions'] as num? ?? 0) >=
                widget.summary.incomeCount &&
            (counts['expenseTransactions'] as num? ?? 0) >=
                widget.summary.expenseCount &&
            (counts['incomeMinorUnits'] as num? ?? 0) >=
                widget.summary.incomeMinorUnits &&
            (counts['expenseMinorUnits'] as num? ?? 0) >=
                widget.summary.expenseMinorUnits;
        setState(() {
          _result = verified
              ? 'Cloud totals verified. ${widget.summary.transactionCount} local transactions were associated and synchronized.'
              : 'All queued changes were acknowledged, but cloud totals could not be verified against this migration summary.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _result =
              'Migration remains in the local database. Fix the issue and retry: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Migrate local records')),
    body: FinoraBackdrop(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const GlassCard(
            child: Text(
              'Nothing is uploaded automatically. Verify ownership of the matching local account and review this summary before associating its records with the signed-in cloud account.',
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              children: [
                _migrationCount('Categories', widget.summary.categoryCount),
                _migrationCount(
                  'Income transactions',
                  widget.summary.incomeCount,
                ),
                _migrationCount(
                  'Expense transactions',
                  widget.summary.expenseCount,
                ),
                _migrationAmount(
                  'Income total',
                  widget.summary.incomeMinorUnits,
                ),
                _migrationAmount(
                  'Expense total',
                  widget.summary.expenseMinorUnits,
                ),
                _migrationAmount(
                  'Net total',
                  widget.summary.netSavingsMinorUnits,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Matching local account password',
              helperText: 'Used only to verify ownership; never uploaded.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _running ? null : _migrate,
            icon: _running
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_outlined),
            label: const Text('Review and migrate'),
          ),
          if (_result != null) ...[
            const SizedBox(height: 12),
            GlassCard(child: Text(_result!)),
          ],
        ],
      ),
    ),
  );

  Widget _migrationCount(String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _migrationAmount(String label, int minorUnits) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          CurrencyFormatter.format(minorUnits / 100),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class AboutFinoraScreen extends StatefulWidget {
  const AboutFinoraScreen({super.key});
  @override
  State<AboutFinoraScreen> createState() => _AboutFinoraScreenState();
}

class _AboutFinoraScreenState extends State<AboutFinoraScreen> {
  PackageInfo? _info;
  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((value) {
      if (mounted) setState(() => _info = value);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About Finora')),
    body: FinoraBackdrop(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          GlassCard(
            tint: context.finora.savingsTint,
            child: Column(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 48,
                  color: AppColors.primaryCoral,
                ),
                const SizedBox(height: 8),
                Text(
                  'FINORA',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Text('Personal finance, in focus.'),
                const SizedBox(height: 8),
                Text(
                  'Version ${_info?.version ?? '…'} (${_info?.buildNumber ?? '…'})',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const GlassCard(
            child: Text(
              'Built with Flutter, Riverpod and local Hive storage. Financial data remains on this device; no cloud sync is configured.',
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            onTap: () => _showInfo(
              context,
              'Privacy policy',
              'FINORA stores your profile and financial records locally on this device. No remote service or cloud backup is configured.',
            ),
            child: const ListTile(
              title: Text('Privacy policy'),
              trailing: Icon(Icons.open_in_new_rounded),
            ),
          ),
          const SizedBox(height: 8),
          GlassCard(
            onTap: () => _showInfo(
              context,
              'Terms',
              'FINORA is a personal tracking utility. Its calculations and reports reflect records entered by the user and are not financial advice.',
            ),
            child: const ListTile(
              title: Text('Terms and conditions'),
              trailing: Icon(Icons.open_in_new_rounded),
            ),
          ),
          const SizedBox(height: 8),
          const GlassCard(
            child: ListTile(
              title: Text('Contact & feedback'),
              subtitle: Text('No contact address is configured in this build.'),
            ),
          ),
        ],
      ),
    ),
  );
  void _showInfo(BuildContext context, String title, String body) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
}

class AppLockOverlay extends ConsumerStatefulWidget {
  const AppLockOverlay({
    required this.userId,
    required this.onUnlocked,
    this.onLogout,
    super.key,
  });
  final String userId;
  final VoidCallback onUnlocked;
  final Future<void> Function()? onLogout;
  @override
  ConsumerState<AppLockOverlay> createState() => _AppLockOverlayState();
}

class _AppLockOverlayState extends ConsumerState<AppLockOverlay> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final valid = await ref
        .read(appLockProvider.notifier)
        .verifyAndUnlock(_pin.text.trim());
    if (!mounted) return;
    if (valid) {
      widget.onUnlocked();
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _error = 'Incorrect PIN. Try again.';
      _pin.clear();
    });
  }

  Future<void> _biometric() async {
    if (_busy) return;
    setState(() => _busy = true);
    final success =
        await ref.read(appLockProvider.notifier).unlockWithBiometrics();
    if (!mounted) return;
    if (success) {
      widget.onUnlocked();
    } else {
      setState(() {
        _busy = false;
        _error = 'Biometric check was not completed. Use your PIN.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.darkViolet : AppColors.savings;

    return PopScope(
      canPop: false,
      child: Material(
        color: theme.scaffoldBackgroundColor,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: tokens.savingsTint,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.lock_rounded,
                            size: 30,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Finora is locked',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enter your 6-digit PIN to continue.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _pin,
                          autofocus: true,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: InputDecoration(
                            labelText: 'Six-digit PIN',
                            prefixIcon: const Icon(Icons.pin_rounded),
                            errorText: _error,
                          ),
                          onChanged: (value) {
                            if (value.trim().length == 6 &&
                                RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                              _unlock();
                            }
                          },
                          onSubmitted: (_) => _unlock(),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.savingsTint,
                              foregroundColor: accent,
                              side: BorderSide(
                                color: accent.withValues(alpha: 0.40),
                              ),
                            ),
                            onPressed: _busy ? null : _unlock,
                            child: _busy
                                ? SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: accent,
                                    ),
                                  )
                                : const Text('Unlock'),
                          ),
                        ),
                        if (lock.biometricEnabled && lock.biometricAvailable)
                          TextButton.icon(
                            onPressed: _busy ? null : _biometric,
                            icon: const Icon(Icons.fingerprint_rounded),
                            label: const Text('Use biometrics'),
                          ),
                        if (widget.onLogout != null)
                          TextButton(
                            onPressed: _busy ? null : widget.onLogout,
                            child: const Text('Log out instead'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
  }
}

class _PinSetupDialog extends StatefulWidget {
  const _PinSetupDialog();

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _first.text.trim();
    final confirm = _second.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      setState(() => _error = 'Enter a 6-digit numeric PIN.');
      return;
    }
    if (pin != confirm) {
      setState(() => _error = 'PINs do not match.');
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set a six-digit PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _first,
            keyboardType: TextInputType.number,
            maxLength: 6,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'New 6-digit PIN',
              hintText: '••••••',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _second,
            keyboardType: TextInputType.number,
            maxLength: 6,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm 6-digit PIN',
              hintText: '••••••',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save PIN'),
        ),
      ],
    );
  }
}
