import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitted = false;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    setState(() => _submitted = true);
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    if (name.isEmpty || username.isEmpty || email.isEmpty || password.isEmpty) {
      return;
    }
    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match.')),
      );
      return;
    }

    final success = await ref.read(authControllerProvider.notifier).register(
          name: name,
          username: username,
          email: email,
          password: password,
        );

    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: FlickColors.background,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                FlickColors.lavenderBright,
                                FlickColors.lavender
                              ],
                            ),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    FlickColors.lavender.withValues(alpha: 0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.movie_filter_rounded,
                              color: FlickColors.background, size: 26),
                        ),
                        const SizedBox(width: 12),
                        RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.8,
                            ),
                            children: [
                              TextSpan(
                                  text: 'Flick',
                                  style: TextStyle(color: FlickColors.text)),
                              TextSpan(
                                  text: 'Rate',
                                  style: TextStyle(
                                      color: FlickColors.lavenderBright)),
                              TextSpan(
                                  text: '.',
                                  style: TextStyle(color: FlickColors.mint)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    GlassPanel(
                      padding: const EdgeInsets.all(24),
                      radius: 28,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Create account',
                            style: TextStyle(
                              color: FlickColors.text,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Join the community and drop your honest cinematic verdicts.',
                            style: TextStyle(
                              color: FlickColors.muted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 22),
                          if (authState.errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: FlickColors.rose.withValues(alpha: 0.12),
                                border: Border.all(
                                    color: FlickColors.rose
                                        .withValues(alpha: 0.4)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded,
                                      color: FlickColors.rose, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      authState.errorMessage!,
                                      style: const TextStyle(
                                        color: FlickColors.rose,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                                color: FlickColors.text, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: 'Full name',
                              labelStyle: const TextStyle(
                                  color: FlickColors.muted, fontSize: 12),
                              prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  color: FlickColors.lavenderBright,
                                  size: 18),
                              errorText: _submitted &&
                                      _nameController.text.trim().isEmpty
                                  ? 'Enter your name'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _usernameController,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                                color: FlickColors.text, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: 'Username',
                              labelStyle: const TextStyle(
                                  color: FlickColors.muted, fontSize: 12),
                              prefixIcon: const Icon(
                                  Icons.alternate_email_rounded,
                                  color: FlickColors.lavenderBright,
                                  size: 18),
                              errorText: _submitted &&
                                      _usernameController.text.trim().isEmpty
                                  ? 'Enter a username'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                                color: FlickColors.text, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: 'Email',
                              labelStyle: const TextStyle(
                                  color: FlickColors.muted, fontSize: 12),
                              prefixIcon: const Icon(Icons.email_outlined,
                                  color: FlickColors.lavenderBright, size: 18),
                              errorText: _submitted &&
                                      _emailController.text.trim().isEmpty
                                  ? 'Enter an email'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                                color: FlickColors.text, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              labelStyle: const TextStyle(
                                  color: FlickColors.muted, fontSize: 12),
                              prefixIcon: const Icon(Icons.lock_outline_rounded,
                                  color: FlickColors.lavenderBright, size: 18),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: FlickColors.muted,
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                              ),
                              errorText:
                                  _submitted && _passwordController.text.isEmpty
                                      ? 'Enter a password'
                                      : null,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _confirmPasswordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _register(),
                            style: const TextStyle(
                                color: FlickColors.text, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: 'Confirm password',
                              labelStyle: const TextStyle(
                                  color: FlickColors.muted, fontSize: 12),
                              prefixIcon: const Icon(Icons.lock_reset_rounded,
                                  color: FlickColors.lavenderBright, size: 18),
                              errorText: _submitted &&
                                      _confirmPasswordController.text !=
                                          _passwordController.text
                                  ? 'Passwords must match'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: authState.isLoading ? null : _register,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: FlickColors.lavender,
                                foregroundColor: FlickColors.background,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                elevation: 0,
                              ),
                              child: authState.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: FlickColors.background,
                                      ),
                                    )
                                  : const Text(
                                      'Create Account',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account?',
                          style:
                              TextStyle(color: FlickColors.muted, fontSize: 12),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Log In',
                            style: TextStyle(
                              color: FlickColors.lavenderBright,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
