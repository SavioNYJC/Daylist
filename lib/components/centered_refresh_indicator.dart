import 'package:material_ui/material_ui.dart';

class CenteredRefreshIndicator extends StatelessWidget {
  const CenteredRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  static const _indicatorSize = 49.0; // 41 px indicator with 4 px margins.

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight;
        final displacement = availableHeight <= _indicatorSize
            ? 0.0
            : (availableHeight - _indicatorSize) / 2;
        return RefreshIndicator(
          displacement: displacement,
          onRefresh: onRefresh,
          child: child,
        );
      },
    );
  }
}
