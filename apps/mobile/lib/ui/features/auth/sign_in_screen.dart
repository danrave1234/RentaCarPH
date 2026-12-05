import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../view_models/renter_view_models.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final email = TextEditingController(), password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool remember = true, hidden = true;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> reset() async {
    var address = email.text;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Reset password'),
        content: TextFormField(
          initialValue: address,
          onChanged: (s) => address = s,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email Address'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          ActionButton('Send reset link', Icons.mail_outline, () async {
            if (!address.contains('@')) {
              throw const FormatException('Enter your email address.');
            }
            await dialog.read<AuthRepository>().reset(address);
            if (dialog.mounted) Navigator.pop(dialog);
            if (mounted) {
              notice(context, 'Check your email for your password reset link.');
            }
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        const CurvedCrimsonHeader(
          'Sign In',
          subtitle: 'Access your RentaCarPH account.',
        ),
        Padding(
          padding: inset,
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (s) => s != null && s.trim().contains('@')
                      ? null
                      : 'Enter your email address.',
                ),
                gap,
                TextFormField(
                  controller: password,
                  obscureText: hidden,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (s) =>
                      s == null || s.isEmpty ? 'Enter your password.' : null,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: remember,
                          onChanged: (v) =>
                              setState(() => remember = v ?? false),
                        ),
                        const Text('Remember me'),
                      ],
                    ),
                    TextButton(
                      onPressed: reset,
                      child: const Text('Forgot Password?'),
                    ),
                  ],
                ),
                ActionButton('Sign In', Icons.login, () async {
                  if (form.currentState!.validate()) {
                    await context.read<AuthRepository>().signIn(
                      email.text,
                      password.text,
                      remember,
                    );
                  }
                }),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.push('/sign-up'),
                  child: const Text("Don't have an account? Sign Up"),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({super.key});
  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  String password = '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: ListView(
      padding: inset,
      children: [
        TextField(
          obscureText: true,
          onChanged: (s) => password = s,
          decoration: const InputDecoration(labelText: 'New password'),
        ),
        gap,
        ActionButton('Save password', Icons.lock_outline, () async {
          if (password.length < 8) {
            throw const FormatException('Use at least eight characters.');
          }
          await context.read<AuthRepository>().newPassword(password);
          if (context.mounted) context.read<SessionViewModel>().recovered();
        }),
      ],
    ),
  );
}
