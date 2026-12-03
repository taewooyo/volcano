// The SDK's Material library is available on the minimum supported Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:volcano_flutter/volcano_flutter.dart';

final _leaf = HeatmapNode(id: 'alpha', label: 'Alpha', value: 20, metric: 2);
final _group = HeatmapNode(
  id: 'tech',
  label: 'Technology',
  value: 0,
  children: [_leaf],
);
final _root = HeatmapNode(
  id: 'root',
  label: 'Market',
  value: 0,
  children: [_group],
);

Widget _app(HeatmapState state, Widget heatmap) => MaterialApp(
  home: Scaffold(
    body: HeatmapBackScope(
      state: state,
      child: Center(
        child: SizedBox(
          width: 300,
          height: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeatmapBreadcrumb(state: state),
              Expanded(child: heatmap),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('drills down, selects, announces and follows system Back', (
    tester,
  ) async {
    final state = HeatmapState(_root);
    addTearDown(state.dispose);
    final callbacks = <String>[];
    await tester.pumpWidget(
      _app(
        state,
        Heatmap(
          state: state,
          onGroupClick: (_) => callbacks.add(state.visibleNode.id),
          onLeafClick: (_) => callbacks.add(state.selectedId!),
        ),
      ),
    );

    await tester.tap(find.text('Technology'));
    await tester.pumpAndSettle();
    expect(state.visibleNode, same(_group));
    expect(callbacks, ['root']);

    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    final selected = tester.getSemantics(
      find.bySemanticsLabel('Alpha, value 20.0, metric +2.0'),
    );
    expect(
      selected,
      // This matcher works on both Flutter 3.35 and current Flutter.
      // ignore: deprecated_member_use
      containsSemantics(
        isSelected: true,
        hasTapAction: true,
        hasLongPressAction: true,
      ),
    );
    expect(callbacks, ['root', 'alpha']);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(state.visibleNode, same(_root));
    expect(state.selectedNode, same(_leaf));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a long-press tooltip and dismisses it on schedule', (
    tester,
  ) async {
    final state = HeatmapState(_root);
    addTearDown(state.dispose);
    final longPresses = <HeatmapNode>[];
    await tester.pumpWidget(
      _app(
        state,
        Heatmap(
          state: state,
          motion: const HeatmapMotion(enabled: false),
          interaction: const HeatmapInteraction(showTooltipOnLongClick: true),
          onLeafLongClick: longPresses.add,
        ),
      ),
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pump();
    expect(longPresses, [same(_leaf)]);
    expect(state.selectedNode, isNull);
    expect(find.text('value 20.0'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('value 20.0'), findsNothing);
  });

  testWidgets('leaves tiny cells accessible when hiding visual text', (
    tester,
  ) async {
    final state = HeatmapState(_leaf);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.square(dimension: 12, child: Heatmap(state: state)),
          ),
        ),
      ),
    );
    expect(find.text('Alpha'), findsNothing);
    expect(
      find.bySemanticsLabel('Alpha, value 20.0, metric +2.0'),
      findsOneWidget,
    );
  });

  testWidgets('shows a fallback for a nonpositive root', (tester) async {
    final state = HeatmapState(
      HeatmapNode(id: 'empty', label: 'Empty', value: 0),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(state, Heatmap(state: state)));
    expect(find.text('No data'), findsOneWidget);
  });
}
