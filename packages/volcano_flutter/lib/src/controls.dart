// Copyright (C) 2023, 2026 taewooyo
// SPDX-License-Identifier: Apache-2.0

// The SDK's Material library is available on the minimum supported Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'heatmap_core.dart';
import 'heatmap_state.dart';
import 'options.dart';

/// Opt-in route integration. System Back navigates up the heatmap first.
class HeatmapBackScope extends StatelessWidget {
  const HeatmapBackScope({super.key, required this.state, required this.child});

  final HeatmapState state;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    child: child,
    builder: (context, child) => PopScope<Object?>(
      canPop: !state.canNavigateUp,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) state.navigateUp();
      },
      child: child!,
    ),
  );
}

/// Shows and navigates to ancestors of the visible group.
class HeatmapBreadcrumb extends StatelessWidget {
  const HeatmapBreadcrumb({
    super.key,
    required this.state,
    this.separator = ' / ',
    this.labels = const HeatmapLabels(),
  });

  final HeatmapState state;
  final String separator;
  final HeatmapLabels labels;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final crumbs = state.breadcrumbs;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (index, crumb) in crumbs.indexed)
              if (index == crumbs.length - 1)
                Semantics(value: labels.currentGroup, child: Text(crumb.label))
              else ...[
                TextButton(
                  onPressed: () => state.navigateToBreadcrumb(index),
                  child: Text(
                    crumb.label,
                    semanticsLabel: '${labels.navigate} ${crumb.label}',
                  ),
                ),
                ExcludeSemantics(child: Text(separator)),
              ],
          ],
        ),
      );
    },
  );
}

class HeatmapBackButton extends StatelessWidget {
  const HeatmapBackButton({
    super.key,
    required this.state,
    this.label = 'Back',
  });

  final HeatmapState state;
  final String label;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => TextButton(
      onPressed: state.canNavigateUp ? state.navigateUp : null,
      child: Text(label),
    ),
  );
}

class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({
    super.key,
    required this.entries,
    this.indicatorSize = 12,
    this.contentColor = const Color(0xFF252525),
  });

  final List<HeatmapLegendEntry> entries;
  final double indicatorSize;
  final Color contentColor;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      for (final entry in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: indicatorSize,
              height: indicatorSize,
              decoration: BoxDecoration(
                color: Color(entry.color),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              entry.label,
              style: TextStyle(fontSize: 12, color: contentColor),
            ),
          ],
        ),
    ],
  );
}
