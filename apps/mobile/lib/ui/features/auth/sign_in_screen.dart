import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/responsive.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../view_models/renter_view_models.dart';
import 'password_visibility_button.dart';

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
          ActionButton('Send reset link', TablerIcons.mail, () async {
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
    body: SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const CurvedCrimsonHeader(
            'Sign In',
            subtitle: 'Access your RentaCarPH account.',
            centerLogo: true,
          ),
          ResponsiveFrame(
            maxWidth: ResponsiveFrame.formWidth,
            child: Padding(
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
                        prefixIcon: Icon(TablerIcons.mail),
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
                        prefixIcon: const Icon(TablerIcons.lock),
                        suffixIcon: PasswordVisibilityButton(
                          hidden: hidden,
                          onPressed: () => setState(() => hidden = !hidden),
                        ),
                      ),
                      validator: (s) => s == null || s.isEmpty
                          ? 'Enter your password.'
                          : null,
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
                    ActionButton('Sign In', TablerIcons.login, () async {
                      if (form.currentState!.validate()) {
                        await context.read<AuthRepository>().signIn(
                          email.text,
                          password.text,
                          remember,
                        );
                      }
                    }),
                    const SizedBox(height: 38),
                    const Row(
                      children: [
                        Expanded(child: Divider(indent: 12, endIndent: 16)),
                        Icon(
                          TablerIcons.car,
                          color: muted,
                          size: 34,
                        ),
                        Icon(TablerIcons.users_group, color: crimson, size: 34),
                        Expanded(child: Divider(indent: 16, endIndent: 12)),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 12, 20, 22),
                      child: Text(
                        'Customers and car owners can create and manage their profiles on RentaCarPH.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text("Don't have an account?"),
                        TextButton(
                          onPressed: () => context.push('/sign-up'),
                          child: const Text(
                            'Sign Up',
                            style: TextStyle(
                              color: crimson,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => context.push('/onboarding'),
                      child: const Text(
                        'View App Introduction',
                        style: TextStyle(color: muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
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
  bool hidePassword = true;
  @override
  Widget build(BuildContext context) => HeaderScaffold(
    maxBodyWidth: ResponsiveFrame.formWidth,
    header: const CurvedCrimsonHeader('Reset password', compact: true),
    body: ResponsiveListView(
      children: [
        TextField(
          obscureText: hidePassword,
          onChanged: (s) => password = s,
          decoration: InputDecoration(
            labelText: 'New password',
            suffixIcon: PasswordVisibilityButton(
              hidden: hidePassword,
              fieldName: 'new password',
              onPressed: () => setState(() => hidePassword = !hidePassword),
            ),
          ),
        ),
        gap,
        ActionButton('Save password', TablerIcons.lock, () async {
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
