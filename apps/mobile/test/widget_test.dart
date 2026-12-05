import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/ui/features/auth/sign_in_screen.dart';
import 'package:rentacarph_mobile/ui/features/auth/sign_up_screen.dart';

void main() {
  testWidgets(
    'sign in form accepts email/password input and toggles password visibility',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
      expect(
        find.text(
          'Customers and car owners can create and manage their profiles on RentaCarPH.',
        ),
        findsOneWidget,
      );
      expect(find.text('View App Introduction'), findsOneWidget);
      expect(find.text('Sign Up'), findsOneWidget);
      final email = find.widgetWithText(TextFormField, 'Email Address');
      final password = find.widgetWithText(TextFormField, 'Password');

      await tester.enterText(email, 'renter@example.com');
      await tester.enterText(password, 'SecretPass123!');
      await tester.pump();

      expect(
        tester.widget<TextFormField>(email).controller!.text,
        'renter@example.com',
      );
      expect(
        tester.widget<TextFormField>(password).controller!.text,
        'SecretPass123!',
      );
      expect(find.textContaining('Demo'), findsNothing);

      final eye = find.byTooltip('Show password');
      await tester.ensureVisible(eye);
      await tester.tap(eye);
      await tester.pump();
      expect(find.byTooltip('Hide password'), findsOneWidget);
      expect(find.byType(SignInScreen), findsOneWidget);
    },
  );

  testWidgets('sign up requires a nonblank street address', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));
    final address = find.widgetWithText(TextFormField, 'Address');
    await tester.ensureVisible(address);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Address'))
          .keyboardType,
      TextInputType.streetAddress,
    );
    final form = tester.state<FormState>(find.byType(Form));
    for (final value in ['', '   ', '42 Osmeña Boulevard, Cebu City']) {
      await tester.enterText(address, value);
      form.validate();
      await tester.pump();
      expect(
        find.text('Enter address.'),
        value.trim().isEmpty ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('sign up toggles password and confirm password independently', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

    bool isHidden(String label) => tester
        .widget<TextField>(find.widgetWithText(TextField, label))
        .obscureText;

    Future<void> tapToggle(String tooltip) async {
      final button = find.byTooltip(tooltip);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
    }

    expect(isHidden('Password'), isTrue);
    expect(isHidden('Confirm Password'), isTrue);

    await tapToggle('Show password');
    expect(isHidden('Password'), isFalse);
    expect(isHidden('Confirm Password'), isTrue);

    await tapToggle('Show confirm password');
    expect(isHidden('Password'), isFalse);
    expect(isHidden('Confirm Password'), isFalse);

    await tapToggle('Hide password');
    expect(isHidden('Password'), isTrue);
    expect(isHidden('Confirm Password'), isFalse);

    await tapToggle('Hide confirm password');
    expect(isHidden('Password'), isTrue);
    expect(isHidden('Confirm Password'), isTrue);
  });
}
