import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/responsive.dart';
import '../../view_models/renter_view_models.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const slides = [
    (
      TablerIcons.car,
      'Verified Cebu Fleet',
      'Browse inspected vehicles from verified Cebu City rental partners.',
    ),
    (
      TablerIcons.map,
      'Google Map Pickup Linkage',
      'Inspect exact Cebu pickup pins on Google Maps and launch turn-by-turn directions in Google Maps or Waze.',
    ),
    (
      TablerIcons.wallet,
      'Instant GCash Checkout & Live Chat',
      'Book with conflict-safe dates, pay securely with GCash, and message vendors in real time.',
    ),
  ];
  final controller = PageController();
  int index = 0;

  Future<void> finish() async {
    if (context.read<SessionViewModel>().userId != null && context.canPop()) {
      context.pop();
      return;
    }
    try {
      await context.read<SessionViewModel>().completeOnboarding();
      if (mounted) context.go('/sign-in');
    } catch (error) {
      if (mounted) notice(context, friendly(error));
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        CurvedCrimsonHeader(
          'Welcome to RentaCarPH',
          centerLogo: true,
          logoHeight: 58,
          actions: TextButton(
            onPressed: finish,
            child: const Text('Skip', style: TextStyle(color: Colors.white)),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: controller,
            itemCount: slides.length,
            onPageChanged: (page) => setState(() => index = page),
            itemBuilder: (_, i) {
              final (icon, title, description) = slides[i];
              return Center(
                child: SingleChildScrollView(
                  child: ResponsiveFrame(
                    maxWidth: ResponsiveFrame.formWidth,
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 48,
                            backgroundColor: rose,
                            child: Icon(icon, size: 48, color: crimson),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 25,
                            ),
                          ),
                          gap,
                          Text(
                            description,
                            textAlign: TextAlign.center,
                            style: const TextStyle(height: 1.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: ResponsiveFrame(
            maxWidth: ResponsiveFrame.formWidth,
            child: Padding(
              padding: inset,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: 'Page ${index + 1} of ${slides.length}',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < slides.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == index ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == index ? crimson : line,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  gap,
                  FilledButton(
                    onPressed: index == slides.length - 1
                        ? finish
                        : () => controller.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          ),
                    child: Text(
                      index == slides.length - 1 ? 'Get Started' : 'Next',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
