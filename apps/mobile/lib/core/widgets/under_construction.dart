import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'common.dart';
import 'curved_crimson_header.dart';
import 'header_actions.dart';

const _status = 'Under Construction';

class UnderConstructionScreen extends StatelessWidget {
  const UnderConstructionScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: CurvedCrimsonHeader(
      title,
      back: true,
      compact: true,
      actions: const MainHeaderActions(),
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Panel(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 32,
                    backgroundColor: roseTint,
                    child: Icon(
                      TablerIcons.barrier_block,
                      color: crimson,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionTitle(_status),
                  const SizedBox(height: 8),
                  const Text(
                    'This module is currently under construction for an '
                    'upcoming development milestone.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () async {
                      final handled = await Navigator.of(context).maybePop();
                      if (!handled && context.mounted) {
                        GoRouter.maybeOf(context)?.go('/home');
                      }
                    },
                    child: const Text('Go Back'),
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

class UnderConstructionCard extends StatelessWidget {
  const UnderConstructionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Panel(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(
              backgroundColor: roseTint,
              child: Icon(TablerIcons.barrier_block, color: crimson),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: rose,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          _status,
                          style: TextStyle(
                            color: crimson,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle ?? 'Available in an upcoming milestone.',
                    style: const TextStyle(color: muted),
                  ),
                ],
              ),
            ),
            if (onTap != null) const Icon(TablerIcons.chevron_right, color: muted),
          ],
        ),
      ),
    ),
  );
}
