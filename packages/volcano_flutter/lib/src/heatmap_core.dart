// Copyright (C) 2023, 2026 taewooyo
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

import 'treemap.dart';

export 'treemap.dart';

/// Immutable heatmap data. Positive descendant weights determine a group's area.
final class HeatmapNode {
  HeatmapNode({
    required this.id,
    required this.label,
    required this.value,
    this.metric,
    this.color,
    this.imageUrl,
    Iterable<HeatmapNode> children = const [],
  }) : children = List.unmodifiable(children) {
    if (id.trim().isEmpty) throw ArgumentError.value(id, 'id');
    if (!value.isFinite) throw ArgumentError.value(value, 'value');
    if (metric?.isFinite == false) throw ArgumentError.value(metric, 'metric');

    final ids = <String>{};
    var childWeight = 0.0;
    var metricWeight = 0.0;
    var weightedMetric = 0.0;
    for (final child in this.children) {
      if (!ids.add(child.id)) {
        throw ArgumentError('Sibling HeatmapNode ids must be unique.');
      }
      childWeight += child.layoutValue;
      final childMetric = child.effectiveMetric;
      if (childMetric != null) {
        metricWeight += child.layoutValue;
        weightedMetric += child.layoutValue * childMetric;
      }
    }
    layoutValue = childWeight > 0 ? childWeight : math.max(0.0, value);
    effectiveMetric =
        metric ?? (metricWeight > 0 ? weightedMetric / metricWeight : null);
  }

  final String id;
  final String label;
  final double value;
  final double? metric;

  /// Optional ARGB color. It overrides the configured scale.
  final int? color;

  /// The library passes this to a logo builder and does not load it directly.
  final String? imageUrl;
  final List<HeatmapNode> children;
  late final double layoutValue;
  late final double? effectiveMetric;

  bool get isLeaf => children.isEmpty;

  HeatmapNode withChildren(Iterable<HeatmapNode> children) => HeatmapNode(
    id: id,
    label: label,
    value: value,
    metric: metric,
    color: color,
    imageUrl: imageUrl,
    children: children,
  );

  HeatmapNode? childById(String id) {
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }

  /// Returns the closest valid ancestor when the path no longer exists.
  HeatmapNode resolve(HeatmapPath path) {
    var current = this;
    for (final id in path.nodeIds) {
      final child = current.childById(id);
      if (child == null) break;
      current = child;
    }
    return current;
  }

  HeatmapNode? filterLeaves(bool Function(HeatmapNode) keep) {
    if (isLeaf) return keep(this) ? this : null;
    final filtered = children
        .map((child) => child.filterLeaves(keep))
        .whereType<HeatmapNode>()
        .toList();
    return filtered.isEmpty ? null : withChildren(filtered);
  }

  HeatmapNode sorted(HeatmapSort sort) {
    if (sort == HeatmapSort.none || isLeaf) return this;
    return withChildren(
      _ordered(children.map((child) => child.sorted(sort)), sort),
    );
  }

  HeatmapNode aggregateSmallChildren(HeatmapAggregation aggregation) =>
      _aggregate(this, aggregation, null);

  HeatmapNode toDisplayTree({
    HeatmapSort sort = HeatmapSort.layoutValueDescending,
    HeatmapAggregation aggregation = const HeatmapAggregation(),
  }) => aggregateSmallChildren(aggregation).sorted(sort);

  HeatmapDisplayTree toDisplayTreeWithSources({
    HeatmapSort sort = HeatmapSort.layoutValueDescending,
    HeatmapAggregation aggregation = const HeatmapAggregation(),
  }) {
    final sources = <HeatmapPath, List<HeatmapNode>>{};
    final root = _aggregate(this, aggregation, sources).sorted(sort);
    final visibleSources = <HeatmapPath, List<HeatmapNode>>{};
    void collect(HeatmapNode node, List<String> path) {
      if (node.isLeaf) {
        final key = HeatmapPath(path);
        final omitted = sources[key];
        if (omitted != null) visibleSources[key] = omitted;
      }
      for (final child in node.children) {
        collect(child, [...path, child.id]);
      }
    }

    if (sources.isNotEmpty) collect(root, const []);
    return HeatmapDisplayTree(root, Map.unmodifiable(visibleSources));
  }
}

final class HeatmapPath {
  HeatmapPath([Iterable<String> ids = const []])
    : nodeIds = List.unmodifiable(ids) {
    if (nodeIds.any((id) => id.trim().isEmpty)) {
      throw ArgumentError('HeatmapPath cannot contain a blank id.');
    }
  }

  final List<String> nodeIds;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HeatmapPath || nodeIds.length != other.nodeIds.length)
      return false;
    for (var index = 0; index < nodeIds.length; index++) {
      if (nodeIds[index] != other.nodeIds[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(nodeIds);
}

enum HeatmapSort { none, layoutValueDescending, labelAscending }

final class HeatmapAggregation {
  const HeatmapAggregation({
    this.minimumChildFraction = 0,
    this.maximumChildren,
    this.othersLabel = 'Others',
  });

  final double minimumChildFraction;
  final int? maximumChildren;
  final String othersLabel;

  void _validate() {
    if (!(minimumChildFraction >= 0 && minimumChildFraction <= 1)) {
      throw ArgumentError.value(minimumChildFraction, 'minimumChildFraction');
    }
    if (maximumChildren case final maximum? when maximum <= 0) {
      throw ArgumentError.value(maximum, 'maximumChildren');
    }
    if (othersLabel.trim().isEmpty) {
      throw ArgumentError.value(othersLabel, 'othersLabel');
    }
  }
}

final class HeatmapDisplayTree {
  const HeatmapDisplayTree(this.root, this.aggregatedSources);

  final HeatmapNode root;
  final Map<HeatmapPath, List<HeatmapNode>> aggregatedSources;
}

List<HeatmapNode> _ordered(Iterable<HeatmapNode> nodes, HeatmapSort sort) {
  final indexed = nodes.indexed.toList();
  if (sort != HeatmapSort.none) {
    indexed.sort((left, right) {
      final order = switch (sort) {
        HeatmapSort.layoutValueDescending => right.$2.layoutValue.compareTo(
          left.$2.layoutValue,
        ),
        HeatmapSort.labelAscending => left.$2.label.compareTo(right.$2.label),
        HeatmapSort.none => 0,
      };
      return order == 0 ? left.$1.compareTo(right.$1) : order;
    });
  }
  return indexed.map((entry) => entry.$2).toList();
}

HeatmapNode _aggregate(
  HeatmapNode root,
  HeatmapAggregation options,
  Map<HeatmapPath, List<HeatmapNode>>? sources,
) {
  options._validate();

  HeatmapNode transform(HeatmapNode node, List<String> path) {
    if (node.isLeaf) return node;
    final children = [
      for (final child in node.children)
        transform(child, sources == null ? const [] : [...path, child.id]),
    ];
    final total = children.fold(0.0, (sum, child) => sum + child.layoutValue);
    if (total <= 0) return node.withChildren(children);

    final qualified = children.where(
      (child) => child.layoutValue / total >= options.minimumChildFraction,
    );
    final maximum = options.maximumChildren;
    final retainedIds =
        (maximum == null
                ? qualified
                : _ordered(
                    qualified,
                    HeatmapSort.layoutValueDescending,
                  ).take(maximum))
            .map((child) => child.id)
            .toSet();

    if (retainedIds.length == children.length) {
      return node.withChildren(children);
    }
    var omittedValue = 0.0;
    var metricWeight = 0.0;
    var weightedMetric = 0.0;
    for (final child in children.where(
      (child) => !retainedIds.contains(child.id),
    )) {
      omittedValue += child.layoutValue;
      final metric = child.effectiveMetric;
      if (metric != null) {
        metricWeight += child.layoutValue;
        weightedMetric += child.layoutValue * metric;
      }
    }

    final siblingIds = children.map((child) => child.id).toSet();
    var othersId = 'volcano::others';
    while (siblingIds.contains(othersId)) {
      othersId += '-';
    }
    if (sources != null) {
      sources[HeatmapPath([...path, othersId])] = List.unmodifiable(
        node.children.where((child) => !retainedIds.contains(child.id)),
      );
    }
    return node.withChildren([
      ...children.where((child) => retainedIds.contains(child.id)),
      HeatmapNode(
        id: othersId,
        label: options.othersLabel,
        value: omittedValue,
        metric: metricWeight > 0 ? weightedMetric / metricWeight : null,
      ),
    ]);
  }

  return transform(root, const []);
}

typedef HeatmapColorScale = int Function(HeatmapNode node);

final class HeatmapLegendEntry {
  const HeatmapLegendEntry(this.label, this.color);

  final String label;
  final int color;
}

final class SignedMetricColorScale {
  SignedMetricColorScale({
    this.maximumAbsoluteMetric = 10,
    this.negative = 0xFFD44848,
    this.neutral = 0xFF6B7280,
    this.positive = 0xFF1E9E63,
  }) {
    if (!maximumAbsoluteMetric.isFinite || maximumAbsoluteMetric <= 0) {
      throw ArgumentError.value(maximumAbsoluteMetric, 'maximumAbsoluteMetric');
    }
  }

  final double maximumAbsoluteMetric;
  final int negative;
  final int neutral;
  final int positive;

  int colorOf(HeatmapNode node) {
    final metric = node.effectiveMetric;
    if (metric == null || metric == 0) return neutral;
    if (metric.isNaN) return 0;
    final target = metric > 0 ? positive : negative;
    final fraction = math.min(1.0, metric.abs() / maximumAbsoluteMetric);
    var color = 0;
    for (final shift in [24, 16, 8, 0]) {
      final start = (neutral >> shift) & 0xFF;
      final end = (target >> shift) & 0xFF;
      color |= (start + (end - start) * fraction).truncate() << shift;
    }
    return color.toUnsigned(32);
  }

  List<HeatmapLegendEntry> legendEntries() => [
    HeatmapLegendEntry('-$maximumAbsoluteMetric', negative),
    HeatmapLegendEntry('0', neutral),
    HeatmapLegendEntry('+$maximumAbsoluteMetric', positive),
  ];
}

/// Lays out positive-weight children in their input order.
List<({HeatmapNode node, TreemapRect rect})> layoutHeatmapChildren(
  HeatmapNode parent,
  int width,
  int height,
) {
  final children = parent.children
      .where((node) => node.layoutValue > 0)
      .toList();
  final rectangles = measureTreemap(
    children.map((node) => node.layoutValue).toList(),
    width,
    height,
  );
  return [
    for (var index = 0; index < rectangles.length; index++)
      (node: children[index], rect: rectangles[index]),
  ];
}
