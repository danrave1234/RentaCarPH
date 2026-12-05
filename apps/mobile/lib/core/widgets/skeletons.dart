import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'responsive.dart';

class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height, radius;
  const ShimmerBox({super.key, this.width, this.height = 14, this.radius = 6});
  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  late final tint = ColorTween(
    begin: const Color(0xffe9ecef),
    end: const Color(0xfff6f7f9),
  ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
    } else if (!controller.isAnimating) {
      controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: tint,
    builder: (_, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: tint.value,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  final List<Widget> parts;
  const _Card(this.parts);
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: line),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: parts,
    ),
  );
}

class _Pair extends StatelessWidget {
  final double height;
  const _Pair({this.height = 22});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(flex: 2, child: ShimmerBox(height: height)),
      const Spacer(),
      Expanded(child: ShimmerBox(height: height)),
    ],
  );
}

class VehicleCardSkeleton extends StatelessWidget {
  const VehicleCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const _Card([
    ShimmerBox(height: 152),
    ShimmerBox(width: 165, height: 22),
    _Pair(height: 16),
    Divider(),
    _Pair(height: 36),
  ]);
}

class BookingCardSkeleton extends StatelessWidget {
  const BookingCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const _Card([
    _Pair(),
    ShimmerBox(width: 154, height: 22),
    ShimmerBox(width: 206),
    ShimmerBox(width: 194),
    Divider(),
    _Pair(height: 38),
  ]);
}

class PaymentCardSkeleton extends StatelessWidget {
  const PaymentCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) =>
      const _Card([_Pair(), ShimmerBox(width: 142), ShimmerBox(width: 184)]);
}

class ProfileCardSkeleton extends StatelessWidget {
  const ProfileCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    spacing: 14,
    children: [
      _Card([
        Center(child: ShimmerBox(width: 80, height: 80, radius: 40)),
        Center(child: ShimmerBox(width: 120)),
        Center(child: ShimmerBox(width: 170)),
        Center(child: ShimmerBox(width: 100, height: 32)),
      ]),
      _Card([
        ShimmerBox(width: 156, height: 20),
        ShimmerBox(width: 140),
        ShimmerBox(width: 200),
      ]),
    ],
  );
}

class VehicleDetailSkeleton extends StatelessWidget {
  const VehicleDetailSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    spacing: 14,
    children: [
      ShimmerBox(height: 215, radius: 0),
      _Card([_Pair(), ShimmerBox(width: 120, height: 24)]),
      _Card([ShimmerBox(width: 160), ShimmerBox(width: 96, height: 32)]),
      _Card([_Pair(height: 16), ShimmerBox(height: 150)]),
    ],
  );
}

class CheckoutSkeleton extends StatelessWidget {
  const CheckoutSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    spacing: 14,
    children: [
      _Card([
        ShimmerBox(width: 150),
        ShimmerBox(height: 130),
        ShimmerBox(width: 200),
      ]),
      _Card([_Pair(height: 40)]),
      _Card([_Pair(), _Pair(), Divider(), _Pair()]),
      _Card([ShimmerBox(height: 44), ShimmerBox(height: 44)]),
    ],
  );
}

class _Tile extends StatelessWidget {
  final double radius;
  final bool trailing;
  const _Tile({this.radius = 22, this.trailing = false});
  @override
  Widget build(BuildContext context) => _Card([
    Row(
      spacing: 12,
      children: [
        ShimmerBox(height: 44, width: 44, radius: radius),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              ShimmerBox(width: 150),
              ShimmerBox(width: 100, height: 12),
            ],
          ),
        ),
        if (trailing) const ShimmerBox(width: 42, height: 20),
      ],
    ),
  ]);
}

class NotificationTileSkeleton extends StatelessWidget {
  const NotificationTileSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const _Tile();
}

class ConversationTileSkeleton extends StatelessWidget {
  const ConversationTileSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const _Tile(trailing: true);
}

class ChatBubbleSkeleton extends StatelessWidget {
  const ChatBubbleSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    spacing: 12,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: ShimmerBox(width: 184, height: 54, radius: 16),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: ShimmerBox(width: 158, height: 48, radius: 16),
      ),
    ],
  );
}

class DocumentRowSkeleton extends StatelessWidget {
  const DocumentRowSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const _Tile(radius: 6, trailing: true);
}

class MapChipSkeleton extends StatelessWidget {
  const MapChipSkeleton({super.key});
  @override
  Widget build(BuildContext context) =>
      const ShimmerBox(width: 158, height: 44, radius: 18);
}

class SkeletonList extends StatelessWidget {
  final Widget item;
  final int count;
  const SkeletonList(this.item, {super.key, this.count = 3});
  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: responsivePadding(context, base: const EdgeInsets.all(16)),
    itemCount: count,
    itemBuilder: (_, _) => item,
    separatorBuilder: (_, _) => const SizedBox(height: 12),
  );
}
