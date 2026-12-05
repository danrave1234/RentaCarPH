import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class RentaCarLogo extends StatelessWidget {
  final double height;
  final bool dark;
  const RentaCarLogo({super.key, this.height = 38, this.dark = false});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'RentaCarPH',
    excludeSemantics: true,
    child: Image.asset(
      dark ? 'assets/images/logo-crimson.png' : 'assets/images/logo-white.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => SizedBox(
        height: height,
        child: FittedBox(
          child: Text(
            'RentaCarPH',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              color: dark ? crimson : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}
