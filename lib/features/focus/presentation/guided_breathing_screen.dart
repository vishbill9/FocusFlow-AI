import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';

/// SCREEN 08 – Guided Breathing (4s inhale / 4s exhale)
class GuidedBreathingScreen extends StatefulWidget {
  const GuidedBreathingScreen({super.key});

  @override
  State<GuidedBreathingScreen> createState() => _GuidedBreathingScreenState();
}

class _GuidedBreathingScreenState extends State<GuidedBreathingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  Timer? _countdownTimer;

  int _totalSeconds = AppConstants.defaultBreathingSeconds;
  int _remainingSeconds = AppConstants.defaultBreathingSeconds;
  bool _running = false;
  bool _inhaling = true;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: AppConstants.breathingPhaseSeconds),
    )..addStatusListener((status) {
        if (!_running) return;
        if (status == AnimationStatus.completed) {
          setState(() => _inhaling = false);
          _breathController.reverse();
        } else if (status == AnimationStatus.dismissed) {
          setState(() => _inhaling = true);
          _breathController.forward();
        }
      });
  }

  void _toggle() {
    if (_running) {
      _pause();
    } else {
      _start();
    }
  }

  void _start() {
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _totalSeconds;
    }
    setState(() => _running = true);
    if (_inhaling) {
      _breathController.forward();
    } else {
      _breathController.reverse();
    }
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _pause();
        setState(() => _remainingSeconds = 0);
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  void _pause() {
    _countdownTimer?.cancel();
    _breathController.stop();
    setState(() => _running = false);
  }

  void _setDuration(int seconds) {
    _pause();
    setState(() {
      _totalSeconds = seconds;
      _remainingSeconds = seconds;
      _inhaling = true;
      _breathController.value = 0;
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _breathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guided Breathing'),
        actions: [
          TextButton(
            onPressed: () {
              _pause();
              context.pop();
            },
            child: const Text('Exit'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text(
                '4s Inhale · 4s Exhale',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final sec in [60, 120, 180])
                    ChoiceChip(
                      label: Text('${sec ~/ 60} min'),
                      selected: _totalSeconds == sec,
                      onSelected: (_) => _setDuration(sec),
                      selectedColor:
                          AppColors.accentSecondary.withValues(alpha: 0.22),
                    ),
                ],
              ),
              Expanded(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _breathController,
                    builder: (context, _) {
                      final eased = Curves.easeInOut.transform(
                        _breathController.value,
                      );
                      final size = 140 + (eased * 105);
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 260,
                            height: 260,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.borderSubtle,
                                width: 1.5,
                              ),
                            ),
                          ),
                          Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  AppColors.accentSecondary
                                      .withValues(alpha: 0.45),
                                  AppColors.accentPrimary
                                      .withValues(alpha: 0.18),
                                ],
                              ),
                              border: Border.all(
                                color: AppColors.accentSecondary
                                    .withValues(alpha: 0.7),
                                width: 2,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _remainingSeconds == 0
                                    ? 'Done'
                                    : (_running
                                        ? (_inhaling ? 'Inhale' : 'Exhale')
                                        : 'Ready'),
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                Formatters.formatTimer(_remainingSeconds),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      label: _running ? 'Pause' : 'Start',
                      icon: _running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      gradient: AppColors.tealGradient,
                      onPressed: _toggle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () {
                      _pause();
                      context.pop();
                    },
                    child: const Text('Exit'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Optional relaxation activity. Stop anytime if uncomfortable.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
