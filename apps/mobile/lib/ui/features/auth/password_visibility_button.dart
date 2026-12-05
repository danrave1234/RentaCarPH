import 'package:material_ui/material_ui.dart';

class PasswordVisibilityButton extends StatelessWidget {
  const PasswordVisibilityButton({
    super.key,
    required this.hidden,
    required this.onPressed,
    this.fieldName = 'password',
  });

  final bool hidden;
  final VoidCallback onPressed;
  final String fieldName;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: hidden ? 'Show $fieldName' : 'Hide $fieldName',
    onPressed: onPressed,
    icon: Icon(
      hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
    ),
  );
}
