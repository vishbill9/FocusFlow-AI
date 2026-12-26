import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/focusflow_widgets.dart';
import 'auth_controller.dart';

/// Sign in or create the optional FocusFlow account.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ctrl = ref.read(authProvider.notifier);
    final ok = _creating
        ? await ctrl.register(_email.text, _password.text, _name.text)
        : await ctrl.signIn(_email.text, _password.text);
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_creating ? 'Create account' : 'Sign in')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const Text(
              'An account lets the AI coach answer and can back up session '
              'totals. Camera processing stays on your phone either way.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            GlassCard(
              child: AutofillGroup(
                child: Column(
                  children: [
                    if (_creating)
                      TextField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name'),
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                      ),
                    TextField(
                      controller: _email,
                      decoration: const InputDecoration(labelText: 'Email'),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                    ),
                    TextField(
                      controller: _password,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText:
                            _creating ? 'At least 12 characters' : null,
                      ),
                      obscureText: true,
                      autofillHints: [
                        _creating
                            ? AutofillHints.newPassword
                            : AutofillHints.password
                      ],
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                ),
              ),
            ),
            if (auth.error != null) ...[
              const SizedBox(height: 12),
              Text(auth.error!,
                  style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 18),
            GradientButton(
              label: _creating ? 'Create account' : 'Sign in',
              isLoading: auth.busy,
              onPressed: _submit,
            ),
            TextButton(
              onPressed: () => setState(() => _creating = !_creating),
              child: Text(_creating
                  ? 'I already have an account'
                  : 'New here? Create an account'),
            ),
          ],
        ),
      ),
    );
  }
}
