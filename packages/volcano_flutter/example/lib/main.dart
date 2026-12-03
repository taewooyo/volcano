// The SDK's Material library is available on the minimum supported Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:volcano_flutter/volcano_flutter.dart';

void main() => runApp(const MaterialApp(home: HeatmapExample()));

class HeatmapExample extends StatefulWidget {
  const HeatmapExample({super.key});

  @override
  State<HeatmapExample> createState() => _HeatmapExampleState();
}

class _HeatmapExampleState extends State<HeatmapExample> {
  static const _groups = {
    'Technology': [
      ('Search', 38.0, 4.2),
      ('Chips', 26.0, -3.0),
      ('Cloud', 19.0, 1.8),
    ],
    'Finance': [('Banks', 25.0, -2.2), ('Insurance', 16.0, 0.8)],
    'Energy': [('Renewables', 21.0, 5.1), ('Utilities', 12.0, -0.7)],
  };

  final _scale = SignedMetricColorScale();
  late final _state = HeatmapState(
    HeatmapNode(
      id: 'market',
      label: 'Market',
      value: 0,
      children: [
        for (final group in _groups.entries)
          HeatmapNode(
            id: group.key,
            label: group.key,
            value: 0,
            children: [
              for (final (label, value, metric) in group.value)
                HeatmapNode(
                  id: label,
                  label: label,
                  value: value,
                  metric: metric,
                ),
            ],
          ),
      ],
    ).toDisplayTree(),
  );

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HeatmapBackScope(
    state: _state,
    child: Scaffold(
      appBar: AppBar(title: const Text('Volcano')),
      body: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HeatmapBackButton(state: _state),
                Expanded(child: HeatmapBreadcrumb(state: _state)),
              ],
            ),
            Expanded(
              child: Heatmap(
                state: _state,
                colorScale: _scale.colorOf,
                displayPolicy: const HeatmapDisplayPolicy(
                  metricFormatter: percentageHeatmapMetric,
                ),
                interaction: const HeatmapInteraction(
                  showTooltipOnLongClick: true,
                ),
              ),
            ),
            const SizedBox(height: 12),
            HeatmapLegend(entries: _scale.legendEntries()),
          ],
        ),
      ),
    ),
  );
}
