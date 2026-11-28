import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/financeflow_mark.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../providers/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({required this.onRegistered, super.key});
  final ValueChanged<String> onRegistered;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey     = GlobalKey<FormState>();
  final _userCtrl    = TextEditingController();
  final _passCtrl    = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _showPass     = false;
  bool _showConfirm  = false;
  bool _submitting   = false;

  @override
  void dispose() {
    _userCtrl.dispose(); _passCtrl.dispose(); _confirmCtrl.dispose();
    super.dispose();
  }

  String? _validateUsername(String? v) {
    final u = v?.trim() ?? '';
    if (u.isEmpty)             { return 'Username is required.'; }
    if (u.length < 3 || u.length > 24) { return 'Use 3 to 24 characters.'; }
    if (!RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(u)) {
      return 'Use letters, numbers, dots or underscores.';
    }
    return null;
  }

  String? _validatePassword(String? v) {
    final p = v ?? '';
    if (p.isEmpty)   { return 'Password is required.'; }
    if (p.length < 8) { return 'Use at least 8 characters.'; }
    if (utf8.encode(p).length > 72) { return 'Too long — max 72 bytes.'; }
    if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final user = await ref.read(authProvider.notifier).register(
        username: _userCtrl.text,
        password: _passCtrl.text,
      );
      if (!mounted) return;
      widget.onRegistered(user.username);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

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
                            Text('Welcome to Finora',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800, letterSpacing: -0.8))
                              .animate().fadeIn(delay: 100.ms, duration: 350.ms)
                              .slideY(begin: 0.1),
                            const SizedBox(height: 6),
                            Text('Manage your money smarter, every day.',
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
                              autofillHints  : const [AutofillHints.newUsername],
                              decoration: const InputDecoration(
                                labelText : 'Username',
                                hintText  : 'e.g. john_doe',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: _validateUsername,
                            ),

                            const SizedBox(height: 14),

                            // Password
                            TextFormField(
                              controller     : _passCtrl,
                              obscureText    : !_showPass,
                              textInputAction: TextInputAction.next,
                              autofillHints  : const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText : 'Password',
                                hintText  : 'At least 8 characters',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip  : _showPass ? 'Hide' : 'Show',
                                  onPressed: () => setState(() => _showPass = !_showPass),
                                  icon: Icon(_showPass
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded),
                                ),
                              ),
                              validator: _validatePassword,
                            ),

                            const SizedBox(height: 14),

                            // Confirm password
                            TextFormField(
                              controller     : _confirmCtrl,
                              obscureText    : !_showConfirm,
                              textInputAction: TextInputAction.done,
                              autofillHints  : const [AutofillHints.newPassword],
                              onFieldSubmitted: (_) => _register(),
                              decoration: InputDecoration(
                                labelText : 'Confirm password',
                                prefixIcon: const Icon(Icons.verified_user_outlined),
                                suffixIcon: IconButton(
                                  tooltip  : _showConfirm ? 'Hide' : 'Show',
                                  onPressed: () => setState(() => _showConfirm = !_showConfirm),
                                  icon: Icon(_showConfirm
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Confirm your password.';
                                if (v != _passCtrl.text) return 'Passwords do not match.';
                                return null;
                              },
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 220.ms, duration: 400.ms)
                       .slideY(begin: 0.05),

                      const SizedBox(height: 18),

                      // ── Register button ─────────────────────────────
                      GlassButton(
                        onPressed : _submitting ? null : _register,
                        isLoading : _submitting,
                        label     : const Text('Create account'),
                        leading   : const Icon(Icons.person_add_rounded),
                      ).animate().fadeIn(delay: 300.ms, duration: 350.ms),

                      const SizedBox(height: 20),

                      // ── Login link ──────────────────────────────────
                      Center(
                        child: Wrap(
                          alignment          : WrapAlignment.center,
                          crossAxisAlignment : WrapCrossAlignment.center,
                          children: [
                            Text('Already have an account?  ',
                                style: theme.textTheme.bodyMedium),
                            TextButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              child    : const Text('Log in'),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 350.ms),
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
