import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../shell/presentation/widgets/focuspath_brand_mark.dart';
import 'auth_controller.dart';

/// Minimalist FocusPath Login & Sign Up screen.
///
/// Shows only:
/// - FocusPath logo
/// - Short 4-word tagline
/// - Clean Email and Password fields
/// - One primary action button ("Log In" / "Sign Up")
/// - Simple bottom toggle to switch between Login and Sign Up
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    ref.read(authControllerProvider.notifier).clearMessages();
    setState(() {
      _isSignUp = !_isSignUp;
      _passwordController.clear();
    });
  }

  String _deriveDisplayName(String email) {
    final local = email.trim().split('@').first;
    final parts = local
        .split(RegExp(r'[._\-+]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1).toLowerCase())
        .toList();
    if (parts.isEmpty) return 'FocusPath User';
    return parts.join(' ');
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final controller = ref.read(authControllerProvider.notifier);
    if (_isSignUp) {
      final email = _emailController.text.trim();
      final switchedToLogin = await controller.signUp(
        name: _deriveDisplayName(email),
        email: email,
        password: _passwordController.text,
      );
      if (switchedToLogin && mounted) {
        setState(() {
          _isSignUp = false;
          _passwordController.clear();
        });
      }
    } else {
      await controller.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final fp = context.fp;

    return Scaffold(
      backgroundColor: fp.softCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: FocusPathBrandMark(size: 46)),
                  const SizedBox(height: 12),
                  Text(
                    'Focus deeply. Grow steadily.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: fp.mutedInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: fp.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: fp.border),
                      boxShadow: [
                        BoxShadow(
                          color: fp.cardShadow,
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              hintText: 'you@example.com',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty || !trimmed.contains('@')) {
                                return 'Enter a valid email address.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: _isSignUp
                                ? const [AutofillHints.newPassword]
                                : const [AutofillHints.password],
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.length < 6) {
                                return 'Password must be at least 6 characters.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: authState.isBusy ? null : _submit,
                            child: authState.isBusy
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(_isSignUp ? 'Sign Up' : 'Log In'),
                          ),
                          if (authState.errorMessage != null) ...[
                            const SizedBox(height: 14),
                            _StatusBanner(
                              message: authState.errorMessage!,
                              isError: true,
                            ),
                          ] else if (authState.infoMessage != null) ...[
                            const SizedBox(height: 14),
                            _StatusBanner(
                              message: authState.infoMessage!,
                              isError: false,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _isSignUp
                            ? 'Already have an account?'
                            : "Don't have an account?",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: fp.mutedInk,
                        ),
                      ),
                      TextButton(
                        onPressed: authState.isBusy ? null : _toggleMode,
                        child: Text(_isSignUp ? 'Log In' : 'Sign Up'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final isDark = context.fp.isDark;
    final bgColor = isError
        ? (isDark ? const Color(0xFF3E1C1C) : FocusPathColors.errorSurface)
        : (isDark ? FocusPathColors.darkPaleSage : FocusPathColors.softMint);
    final fgColor = isError
        ? (isDark ? const Color(0xFFF48C8C) : FocusPathColors.errorCoral)
        : (isDark
            ? FocusPathColors.darkAccentGreen
            : FocusPathColors.deepForestGreen);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: fgColor.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: fgColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
