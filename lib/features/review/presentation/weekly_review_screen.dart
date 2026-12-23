import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';

/// Weekly reflection screen mirroring `#view-review` in `Frontend/index.html`.
class WeeklyReviewScreen extends ConsumerStatefulWidget {
  const WeeklyReviewScreen({super.key});

  @override
  ConsumerState<WeeklyReviewScreen> createState() => _WeeklyReviewScreenState();
}

class _WeeklyReviewScreenState extends ConsumerState<WeeklyReviewScreen> {
  late final TextEditingController _winsController;
  late final TextEditingController _blocksController;
  late final TextEditingController _energyController;
  late final TextEditingController _nextController;
  late final TextEditingController _restPlanController;

  @override
  void initState() {
    super.initState();
    final review = ref.read(authControllerProvider).appState.review;
    _winsController = TextEditingController(text: review.wins);
    _blocksController = TextEditingController(text: review.blocks);
    _energyController = TextEditingController(text: review.energy);
    _nextController = TextEditingController(text: review.next);
    _restPlanController = TextEditingController(text: review.restPlan);
  }

  @override
  void dispose() {
    _winsController.dispose();
    _blocksController.dispose();
    _energyController.dispose();
    _nextController.dispose();
    _restPlanController.dispose();
    super.dispose();
  }

  Future<void> _saveReview() async {
    await ref.read(authControllerProvider.notifier).saveWeeklyReview(
          wins: _winsController.text,
          blocks: _blocksController.text,
          energy: _energyController.text,
          next: _nextController.text,
          restPlan: _restPlanController.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Weekly review saved. One improvement is enough.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final savedAt = ref.watch(authControllerProvider).appState.review.savedAt;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: FocusPathColors.creamBackground,
      appBar: AppBar(
        backgroundColor: FocusPathColors.creamBackground,
        title: const Text('Weekly Review'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'Weekly reset',
            title: 'Review, learn, and adjust.',
            description:
                'Improvement comes from noticing what worked and making one realistic adjustment for the week ahead.',
            icon: Icons.autorenew_rounded,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.edit_note_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Weekly reflection',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (savedAt != null && savedAt.isNotEmpty)
                      FocusPathBadge(label: 'Saved $savedAt'),
                  ],
                ),
                const SizedBox(height: 14),
                _PromptBox(
                  label: '1. What went well?',
                  hint: 'Small wins count…',
                  controller: _winsController,
                ),
                const SizedBox(height: 12),
                _PromptBox(
                  label: '2. What distracted or slowed me down?',
                  hint: 'Be curious, not judgmental…',
                  controller: _blocksController,
                ),
                const SizedBox(height: 12),
                _PromptBox(
                  label: '3. When was my energy best?',
                  hint: 'Time of day, sleep, environment…',
                  controller: _energyController,
                ),
                const SizedBox(height: 12),
                _PromptBox(
                  label: '4. One change for next week',
                  hint: 'Make it specific and realistic…',
                  controller: _nextController,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _restPlanController,
                  decoration: const InputDecoration(
                    labelText: 'My flexibility / recovery plan',
                    hintText: 'e.g. Keep Sunday light and resume Monday',
                  ),
                ),
                const SizedBox(height: 16),
                FocusPathButton(
                  label: 'Save weekly review',
                  icon: Icons.check_rounded,
                  onPressed: _saveReview,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PromptBox extends StatelessWidget {
  const _PromptBox({
    required this.label,
    required this.hint,
    required this.controller,
  });

  final String label;
  final String hint;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FocusPathColors.emptySurface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: hint,
              fillColor: FocusPathColors.cardSurface,
            ),
          ),
        ],
      ),
    );
  }
}
