import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../settings/presentation/settings_controller.dart';

/// SCREEN 02 – Onboarding (3 slides)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _pageIndex = 0;

  static const _slides = [
    _OnboardingSlide(
      icon: Icons.timer_outlined,
      accent: AppColors.accentPrimary,
      title: 'Focus Better',
      subtitle: 'Adaptive focus sessions built around your pace.',
      body:
          'Configure deep work and break intervals that run seamlessly offline. '
          'When optional monitoring is active, FocusFlow suggests gentle breaks — never interrupting your flow.',
    ),
    _OnboardingSlide(
      icon: Icons.monitor_heart_outlined,
      accent: AppColors.accentSecondary,
      title: 'Understand Your Signals',
      subtitle: 'Camera-based pulse & breathing via Presage SmartSpectra.',
      body:
          'Measurements depend on lighting, stability, and device support. '
          'FocusFlow AI is not a medical device and never diagnoses stress, fatigue, or any condition.',
    ),
    _OnboardingSlide(
      icon: Icons.auto_awesome_outlined,
      accent: AppColors.accentPrimary,
      title: 'Personalised AI Coaching',
      subtitle: 'Optional session summaries with transparent privacy.',
      body:
          'Only anonymized, structured session metrics are ever shared with external AI providers — and only with your explicit consent. Raw video is never stored or sent.',
    ),
  ];

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go('/consent');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _pageIndex == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const FocusFlowLogo(size: 32, showText: true),
                  TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _pageIndex = index),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 152,
                            height: 152,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  slide.accent.withValues(alpha: 0.28),
                                  slide.accent.withValues(alpha: 0.04),
                                ],
                              ),
                              border: Border.all(
                                color: slide.accent.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              slide.icon,
                              size: 68,
                              color: slide.accent,
                            ),
                          ),
                          const SizedBox(height: 36),
                          Text(
                            slide.title,
                            style: Theme.of(context).textTheme.headlineLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            slide.subtitle,
                            style: TextStyle(
                              color: slide.accent,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            slide.body,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontSize: 14.5, height: 1.55),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _pageIndex == i ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _pageIndex == i
                          ? AppColors.accentPrimary
                          : AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              GradientButton(
                label: isLast ? 'Get Started' : 'Next',
                icon: isLast ? Icons.arrow_forward_rounded : null,
                onPressed: () {
                  if (isLast) {
                    _finish();
                  } else {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.body,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String body;
}
