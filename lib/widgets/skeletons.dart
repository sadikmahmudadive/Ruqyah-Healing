import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'animations/shimmer.dart';

/// The loading placeholder of a list: shimmering cards, each with an avatar and
/// two lines. Sizes itself to its rows, so it fits inside a scroll view.
class SkeletonList extends StatelessWidget {
  final int count;
  final EdgeInsets padding;

  const SkeletonList({
    super.key,
    this.count = 3,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: [
          ShimmerBox(width: 46, height: 46, radius: 23),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: 150, height: 14, radius: 6),
                SizedBox(height: 10),
                ShimmerBox(width: double.infinity, height: 12, radius: 6),
              ],
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: 'Loading',
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < count; i++) card],
        ),
      ),
    );
  }
}

/// A [SkeletonList] that fills a screen body.
class SkeletonPage extends StatelessWidget {
  final int count;
  const SkeletonPage({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(20),
    child: SkeletonList(count: count),
  );
}
