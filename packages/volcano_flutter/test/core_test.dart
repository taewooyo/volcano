import 'package:flutter_test/flutter_test.dart';
import 'package:volcano_flutter/volcano_flutter.dart';

HeatmapNode node(
  String id,
  double value, {
  double? metric,
  List<HeatmapNode> children = const [],
}) => HeatmapNode(
  id: id,
  label: id,
  value: value,
  metric: metric,
  children: children,
);

void main() {
  // Same inputs and expected coordinates as the Kotlin SquarifiedMeasurerTest.
  test('matches Kotlin coordinates with integer truncation', () {
    expect(measureTreemap([6, 3, 1], 300, 200), [
      (x: 0, y: 0, width: 180, height: 200),
      (x: 180, y: 0, width: 120, height: 150),
      (x: 180, y: 150, width: 120, height: 50),
    ]);
    expect(measureTreemap([6, 3, 1], 200, 300), [
      (x: 0, y: 0, width: 200, height: 180),
      (x: 0, y: 180, width: 150, height: 120),
      (x: 150, y: 180, width: 50, height: 120),
    ]);
  });

  test('dense Kotlin fixture stays within the requested bounds', () {
    final result = measureTreemap(
      List.generate(5000, (index) => (index % 20 + 1).toDouble()),
      1200,
      800,
    );
    expect(result, hasLength(5000));
    for (final rect in result) {
      expect(rect.x, inInclusiveRange(0, 1200));
      expect(rect.y, inInclusiveRange(0, 800));
      expect(rect.width, inInclusiveRange(0, 1200 - rect.x));
      expect(rect.height, inInclusiveRange(0, 800 - rect.y));
    }
  });

  test('calculates weighted metrics and signed ARGB values', () {
    final tree = node(
      'root',
      99,
      children: [
        node('first', 30, metric: 5),
        node('second', 20, metric: 10),
        node('zero', -1, metric: -10),
      ],
    );
    final scale = SignedMetricColorScale();
    expect(tree.layoutValue, 50);
    expect(tree.effectiveMetric, 7);
    expect(scale.colorOf(tree), 0xFF35906B);
    expect(scale.colorOf(node('down', 2, metric: -5)), 0xFF9F5D64);
    expect(scale.colorOf(node('neutral', 2)), 0xFF6B7280);
    expect(layoutHeatmapChildren(tree, 300, 200).map((cell) => cell.node.id), [
      'first',
      'second',
    ]);
  });

  test(
    'keeps stable order and original Others sources only for visible paths',
    () {
      final large = node('large', 80, metric: 2);
      final small = node('small', 15, metric: -1);
      final tiny = node('volcano::others', 5, metric: 1);
      final root = node('root', 0, children: [large, small, tiny]);
      final tree = root.toDisplayTreeWithSources(
        aggregation: const HeatmapAggregation(minimumChildFraction: 0.2),
      );
      final path = HeatmapPath(['volcano::others-']);
      expect(tree.root.children.map((child) => child.label), [
        'large',
        'Others',
      ]);
      expect(tree.root.resolve(path).value, 20);
      expect(tree.root.resolve(path).metric, -0.5);
      expect(tree.aggregatedSources[path], [same(small), same(tiny)]);
      expect(root.filterLeaves((leaf) => leaf.id == 'small')!.children, [
        same(small),
      ]);

      final nested =
          node(
            'root',
            0,
            children: [
              large,
              node('nested', 0, children: [small, tiny]),
            ],
          ).toDisplayTreeWithSources(
            aggregation: const HeatmapAggregation(maximumChildren: 1),
          );
      expect(nested.aggregatedSources.keys, [
        HeatmapPath(['volcano::others']),
      ]);
      final equalWeights = node(
        'root',
        0,
        children: [node('z', 5), node('a', 5)],
      );
      expect(equalWeights.toDisplayTree().children.map((child) => child.id), [
        'z',
        'a',
      ]);
    },
  );

  test('snapshots children and rejects invalid inputs', () {
    final list = [node('leaf', 1)];
    final parent = node('parent', 0, children: list);
    list.clear();
    expect(parent.children, hasLength(1));
    expect(() => parent.children.clear(), throwsUnsupportedError);
    expect(
      () => node('parent', 0, children: [node('dup', 1), node('dup', 1)]),
      throwsArgumentError,
    );
    expect(() => node('bad', double.nan), throwsArgumentError);
    expect(
      () => parent.toDisplayTree(
        aggregation: const HeatmapAggregation(maximumChildren: 0),
      ),
      throwsArgumentError,
    );
  });

  // Repeated IDs and refresh/removal cases from Compose HeatmapStateTest.
  test(
    'resolves repeated IDs, refreshes selection, and falls back after removal',
    () {
      final leaf = node('leaf', 1);
      final nested = node('group', 0, children: [leaf]);
      final outer = node('group', 0, children: [nested]);
      final root = node('root', 0, children: [outer]);
      final state = HeatmapState(root);
      addTearDown(state.dispose);

      expect(state.drillDown(nested), isTrue);
      state.select(leaf);
      final replacement = node('leaf', 5);
      final updatedNested = nested.withChildren([replacement]);
      state.updateRoot(
        root.withChildren([
          outer.withChildren([updatedNested]),
        ]),
      );
      expect(state.navigationPath, HeatmapPath(['group', 'group']));
      expect(state.visibleNode, same(updatedNested));
      expect(state.selectionPath, HeatmapPath(['group', 'group', 'leaf']));
      expect(state.isSelected(replacement), isTrue);
      expect(state.isSelected(leaf), isFalse);
      expect(state.navigateToPath(state.selectionPath!), isFalse);
      expect(state.navigateToPath(HeatmapPath(['missing'])), isFalse);

      state.updateRoot(
        root.withChildren([
          outer.withChildren([node('other', 1)]),
        ]),
      );
      expect(state.navigationPath, HeatmapPath(['group']));
      expect(state.selectedNode, isNull);
      expect(state.navigateUp(), isTrue);
      expect(state.canNavigateUp, isFalse);

      state.updateRoot(root);
      expect(state.drillDownById('group'), isTrue);
      state.select(leaf);
      state.updateRoot(node('different', 1));
      expect(state.navigationPath, HeatmapPath());
      expect(state.selectionPath, isNull);
    },
  );
}
