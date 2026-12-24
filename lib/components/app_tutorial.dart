import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:showcaseview/showcaseview.dart';

const appTutorialShowcaseScope = 'daylist-home-tutorial';
const appTutorialStepCount = 8;
const appTutorialStepTitles = [
  'Make a playlist',
  'Plan together with a Blend',
  'How to start a Blend',
  'Add your first event',
  'Add a second event',
  'Explore event controls',
  'Rearrange your day',
  'Drag to reorder',
];

class AppTutorialSpotlight extends StatelessWidget {
  const AppTutorialSpotlight({
    super.key,
    required this.showcaseKey,
    required this.scope,
    required this.step,
    required this.stepCount,
    required this.title,
    required this.description,
    required this.child,
    required this.onNext,
    this.nextLabel = 'Next',
  });

  final GlobalKey showcaseKey;
  final String scope;
  final int step;
  final int stepCount;
  final String title;
  final String description;
  final Widget child;
  final VoidCallback onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    return Showcase.withWidget(
      key: showcaseKey,
      scope: scope,
      targetShapeBorder: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      targetPadding: const EdgeInsets.all(7),
      onTargetClick: () {},
      disposeOnTap: false,
      container: _TutorialTooltip(
        step: step,
        stepCount: stepCount,
        title: title,
        description: description,
        onNext: onNext,
        nextLabel: nextLabel,
      ),
      child: child,
    );
  }
}

class _TutorialTooltip extends StatelessWidget {
  const _TutorialTooltip({
    required this.step,
    required this.stepCount,
    required this.title,
    required this.description,
    required this.onNext,
    required this.nextLabel,
  });

  final int step;
  final int stepCount;
  final String title;
  final String description;
  final VoidCallback onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Material(
        color: colors.surface,
        elevation: 8,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(step),
                      tween: Tween(begin: 0, end: step / stepCount),
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: colors.surfaceContainerHighest,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '$step of $stepCount',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(description, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: _AnimatedNextButton(label: nextLabel, onPressed: onNext),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedNextButton extends StatefulWidget {
  const _AnimatedNextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_AnimatedNextButton> createState() => _AnimatedNextButtonState();
}

class _AnimatedNextButtonState extends State<_AnimatedNextButton> {
  bool _isAnimating = false;

  Future<void> _press() async {
    if (_isAnimating) return;
    setState(() => _isAnimating = true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    setState(() => _isAnimating = false);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _isAnimating ? 0.96 : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOutCubic,
      child: FilledButton.icon(
        onPressed: _isAnimating ? null : () => unawaited(_press()),
        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
        label: Text(widget.label),
      ),
    );
  }
}
