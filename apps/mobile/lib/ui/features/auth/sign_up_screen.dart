import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/responsive.dart';
import '../../../data/repositories/auth_repository.dart';
import 'password_visibility_button.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final form = GlobalKey<FormState>();
  String name = '', email = '', phone = '', address = '';
  String password = '', confirm = '';
  bool agreed = false;
  bool hidePassword = true, hideConfirm = true;
  Widget field(
    String label,
    IconData icon,
    ValueChanged<String> change, {
    bool secret = false,
    VoidCallback? toggleVisibility,
    TextInputType? keyboard,
    String? Function(String)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      obscureText: secret,
      keyboardType: keyboard,
      onChanged: change,
      validator: (v) => v == null || v.trim().isEmpty
          ? 'Enter ${label.toLowerCase()}.'
          : check?.call(v),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: toggleVisibility == null
            ? null
            : PasswordVisibilityButton(
                hidden: secret,
                onPressed: toggleVisibility,
                fieldName: label.toLowerCase(),
              ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const CurvedCrimsonHeader(
            'Create Your Account',
            back: true,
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
                    field('Full Name', TablerIcons.user, (s) => name = s),
                    field(
                      'Email Address',
                      TablerIcons.mail,
                      (s) => email = s,
                      keyboard: TextInputType.emailAddress,
                      check: (s) =>
                          s.contains('@') ? null : 'Enter a valid email.',
                    ),
                    field(
                      'Mobile Number',
                      TablerIcons.phone,
                      (s) => phone = s,
                      keyboard: TextInputType.phone,
                      check: (s) => RegExp(r'^\+?[\d\s()-]{7,20}$').hasMatch(s)
                          ? null
                          : 'Enter a valid mobile number.',
                    ),
                    field(
                      'Address',
                      TablerIcons.map_pin,
                      (s) => address = s,
                      keyboard: TextInputType.streetAddress,
                    ),
                    field(
                      'Password',
                      TablerIcons.lock,
                      (s) => password = s,
                      secret: hidePassword,
                      toggleVisibility: () =>
                          setState(() => hidePassword = !hidePassword),
                      check: (s) => s.length >= 8
                          ? null
                          : 'Use at least eight characters.',
                    ),
                    field(
                      'Confirm Password',
                      TablerIcons.lock,
                      (s) => confirm = s,
                      secret: hideConfirm,
                      toggleVisibility: () =>
                          setState(() => hideConfirm = !hideConfirm),
                      check: (s) =>
                          s == password ? null : 'Passwords must match.',
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: agreed,
                      onChanged: (v) => setState(() => agreed = v ?? false),
                      title: const Text(
                        'I agree to the Terms and Conditions and Privacy Policy.',
                      ),
                    ),
                    gap,
                    ActionButton(
                      'Create Account',
                      TablerIcons.user_plus,
                      () async {
                        if (!form.currentState!.validate()) return;
                        if (!agreed) {
                          throw const FormatException(
                            'Accept the terms and privacy policy to create your account.',
                          );
                        }
                        final signedIn = await context
                            .read<AuthRepository>()
                            .register(name, email, phone, address, password);
                        if (!context.mounted || signedIn) return;
                        notice(
                          context,
                          'Check your email to confirm your account, then sign in.',
                        );
                        Navigator.of(context).pop();
                      },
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
