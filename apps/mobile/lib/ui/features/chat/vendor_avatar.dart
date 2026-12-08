import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

class VendorAvatar extends StatelessWidget {
  final String? logoUrl, ownerAvatarUrl;
  final double size;
  const VendorAvatar({
    super.key,
    this.logoUrl,
    this.ownerAvatarUrl,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: rose,
      child: Icon(TablerIcons.building_store, size: size * .5, color: red),
    );
    Widget photo(String url, Widget onError) => CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => onError,
    );
    final owner = ownerAvatarUrl?.trim() ?? '';
    final logo = logoUrl?.trim() ?? '';
    Widget avatar = fallback;
    if (owner.isNotEmpty && owner != logo) avatar = photo(owner, avatar);
    if (logo.isNotEmpty) avatar = photo(logo, avatar);
    return ClipOval(
      child: SizedBox.square(dimension: size, child: avatar),
    );
  }
}
