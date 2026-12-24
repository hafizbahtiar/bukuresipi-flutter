import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme_constant.dart';

/// Keep the summary and the activity in one scroll view, including on a tablet.
class LedgerLayout extends StatelessWidget {
  const LedgerLayout({
    super.key,
    required this.summary,
    required this.activity,
  });
  final List<Widget> summary;
  final List<Widget> activity;
  static const splitWidth = 960.0;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      if (width < splitWidth) {
        return SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: width > readableWidth ? (width - readableWidth) / 2 : 0,
          ),
          sliver: SliverMainAxisGroup(slivers: [...summary, ...activity]),
        );
      }
      return SliverPadding(
        padding: EdgeInsets.symmetric(
          horizontal: width > 2 * readableWidth
              ? (width - 2 * readableWidth) / 2
              : 0,
        ),
        sliver: SliverCrossAxisGroup(
          slivers: [
            for (final group in [summary, activity])
              SliverCrossAxisExpanded(
                flex: 1,
                sliver: SliverMainAxisGroup(slivers: group),
              ),
          ],
        ),
      );
    },
  );
}
