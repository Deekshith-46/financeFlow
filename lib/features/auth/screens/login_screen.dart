import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/financeflow_mark.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../providers/auth_provider.dart';
import 'register_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _kRememberedKey = 'financeflow_remembered_username';

  final _formKey  = GlobalKey<FormState>();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _showPass    = false;
  bool _rememberMe  = false;
  bool _submitting  = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kRememberedKey);
    if (!mounted || saved == null) return;
    setState(() { _userCtrl.text = saved; _rememberMe = true; });
  }

  @override
  void dispose() {
    _userCtrl.dispose(); _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(authProvider.notifier).login(
        username: _userCtrl.text,
        password: _passCtrl.text,
      );
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString(_kRememberedKey, _userCtrl.text.trim());
      } else {
        await prefs.remove(_kRememberedKey);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _openRegister() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RegisterScreen(
        onRegistered: (username) {
          Navigator.of(context).pop();
          _userCtrl.text = username;
          _passCtrl.clear();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Account created. You can now log in.')));
        },
      ),
    ),
  );

  void _forgotPassword() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon : const Icon(Icons.lock_reset_rounded),
      title: const Text('Password recovery'),
      content: const Text(
        'Finora stores accounts locally on this device and has no online password '
        'reset. If you forget your password, the local account cannot be recovered. '
        'Keep your password in a safe place.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Got it')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      // ── Logo + heading ──────────────────────────────
                      Center(
                        child: Column(
                          children: [
                            const FinanceFlowMark(size: 60)
                                .animate()
                                .scale(begin: const Offset(0.6, 0.6),
                                    duration: 500.ms, curve: Curves.elasticOut)
                                .fadeIn(duration: 300.ms),
                            const SizedBox(height: 20),
                            Text('Welcome back',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800, letterSpacing: -0.8))
                              .animate().fadeIn(delay: 100.ms, duration: 350.ms)
                              .slideY(begin: 0.1),
                            const SizedBox(height: 6),
                            Text('Your financial picture is right where you left it.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: tokens.textSecondary))
                              .animate().fadeIn(delay: 160.ms, duration: 350.ms),
                          ],
                        ),
                      ),

                      const SizedBox(height: 36),

                      // ── Fields card ─────────────────────────────────
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // Username
                            TextFormField(
                              controller     : _userCtrl,
                              textInputAction: TextInputAction.next,
                              autofillHints  : const [AutofillHints.username],
                              decoration: const InputDecoration(
                                labelText : 'Username',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter your username.' : null,
                            ),

                            const SizedBox(height: 14),

                            // Password
                            TextFormField(
                              controller     : _passCtrl,
                              obscureText    : !_showPass,
                              textInputAction: TextInputAction.done,
                              autofillHints  : const [AutofillHints.password],
                              onFieldSubmitted: (_) => _login(),
                              decoration: InputDecoration(
                                labelText : 'Password',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip  : _showPass ? 'Hide' : 'Show',
                                  onPressed: () => setState(() => _showPass = !_showPass),
                                  icon: Icon(_showPass
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded),
                                ),
                              ),
                              validator: (v) => (v == null || v.isEmpty)
                                  ? 'Enter your password.' : null,
                            ),

                            const SizedBox(height: 8),

                            // Remember me + Forgot
                            Row(
                              children: [
                                Checkbox.adaptive(
                                  value           : _rememberMe,
                                  visualDensity   : VisualDensity.compact,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  onChanged: (v) => setState(() => _rememberMe = v ?? false),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () => setState(() => _rememberMe = !_rememberMe),
                                  child: const Text('Remember me'),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: _forgotPassword,
                                  style    : TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6)),
                                  child: const Text('Forgot password?'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 220.ms, duration: 400.ms)
                       .slideY(begin: 0.05),

                      const SizedBox(height: 18),

                      // ── Login button ────────────────────────────────
                      GlassButton(
                        onPressed : _submitting ? null : _login,
                        isLoading : _submitting,
                        label     : const Text('Log in'),
                        leading   : const Icon(Icons.login_rounded),
                      ).animate().fadeIn(delay: 300.ms, duration: 350.ms),

                      const SizedBox(height: 20),

                      // ── Register link ───────────────────────────────
                      Center(
                        child: Wrap(
                          alignment           : WrapAlignment.center,
                          crossAxisAlignment  : WrapCrossAlignment.center,
                          children: [
                            Text("New to Finora?  ",
                                style: theme.textTheme.bodyMedium),
                            TextButton(
                              onPressed: _openRegister,
                              child    : const Text('Create account'),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 350.ms),

                      const SizedBox(height: 14),

                      Center(
                        child: Text(
                          'Your account stays securely on this device.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: tokens.textMuted),
                        ),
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
