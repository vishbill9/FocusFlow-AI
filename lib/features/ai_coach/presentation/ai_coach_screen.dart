import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import 'ai_coach_controller.dart';

/// SCREEN 10 – AI Coach
class AiCoachScreen extends ConsumerStatefulWidget {
  const AiCoachScreen({super.key});

  @override
  ConsumerState<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends ConsumerState<AiCoachScreen> {
  final _inputController = TextEditingController();

  static const _suggestedQuestions = [
    'How was my latest focus session?',
    'What patterns do you observe?',
    'How can I organise my next session?',
    'Suggest a better focus routine.',
  ];

  void _send(String text) {
    if (text.trim().isEmpty) return;
    _inputController.clear();
    ref.read(aiCoachProvider.notifier).askCoach(text);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coach = ref.watch(aiCoachProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Coach'),
        actions: [
          IconButton(
            tooltip: 'Privacy Settings',
            icon: const Icon(Icons.shield_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!settings.aiDataSharingEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  borderColor: AppColors.warning.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.warning,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'AI data sharing is off. Enable it in Settings to send session totals (never video) to the FocusFlow AI coach.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/settings'),
                        child: const Text('Settings'),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'The coach is an AI model on the FocusFlow server. It sees your message and your last session\'s totals, never video.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  if (coach.insights.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Recent Session Summary',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        coach.insights.first.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (coach.messages.isEmpty) ...[
                    const EmptyStateCard(
                      icon: Icons.auto_awesome_rounded,
                      title: 'Ask FocusFlow AI Coach',
                      message:
                          'Get practical, non-medical reflections based on your structured session history. Raw camera footage is never sent.',
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final q in _suggestedQuestions)
                          ActionChip(
                            label: Text(q, style: const TextStyle(fontSize: 12.5)),
                            onPressed: () => _send(q),
                            backgroundColor: AppColors.surfaceElevated,
                            side: const BorderSide(color: AppColors.borderSubtle),
                          ),
                      ],
                    ),
                  ] else
                    for (final msg in coach.messages)
                      Align(
                        alignment: msg.isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.82,
                          ),
                          decoration: BoxDecoration(
                            color: msg.isUser
                                ? AppColors.accentPrimary
                                : AppColors.backgroundSecondary,
                            borderRadius: BorderRadius.circular(16),
                            border: msg.isUser
                                ? null
                                : Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                msg.content,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                              if (!msg.isUser && msg.aiMade)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Text(
                                    'AI-made. Wellness guidance only, not medical advice.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  if (coach.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Thinking...',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.backgroundSecondary,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      onSubmitted: _send,
                      decoration: const InputDecoration(
                        hintText: 'Ask about your focus patterns...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: coach.isLoading
                        ? null
                        : () => _send(_inputController.text),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                    ),
                    icon: const Icon(
                      Icons.send_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
