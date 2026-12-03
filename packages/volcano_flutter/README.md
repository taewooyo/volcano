# Volcano for Flutter

`volcano_flutter` brings Volcano's hierarchical heatmap to Flutter on Android and iOS. It uses Flutter widgets and a Dart port of the Kotlin calculation core. Flutter Web and Desktop are outside the initial support scope.

## Install

With Flutter 3.35 or later, run this in your app directory:

```sh
flutter pub add volcano_flutter
```

See the [Flutter guide](https://taewooyo.github.io/volcano/en/docs/flutter) for API examples and [한국어 문서](https://taewooyo.github.io/volcano/ko/docs/flutter) for the Korean guide.

To use a checked-out copy, add a path to your app's `pubspec.yaml`. The example assumes a Volcano checkout beside your app directory.

```yaml
dependencies:
  volcano_flutter:
    path: ../volcano/packages/volcano_flutter
```

Run `flutter pub get` in your app.

## Render a heatmap

Create `HeatmapState` in your host widget's state and dispose of it with the host.

```dart
import 'package:flutter/material.dart';
import 'package:volcano_flutter/volcano_flutter.dart';

final heatmap = HeatmapState(
  HeatmapNode(id: 'market', label: 'Market', value: 0, children: [
    HeatmapNode(id: 'tech', label: 'Technology', value: 0, children: [
      HeatmapNode(id: 'alpha', label: 'Alpha', value: 60, metric: 4.2),
      HeatmapNode(id: 'beta', label: 'Beta', value: 40, metric: -2.1),
    ]),
  ]),
);

Widget buildHeatmap() => HeatmapBackScope(
  state: heatmap,
  child: Column(
    children: [
      HeatmapBackButton(state: heatmap),
      HeatmapBreadcrumb(state: heatmap),
      Expanded(child: Heatmap(
        state: heatmap,
        interaction: const HeatmapInteraction(showTooltipOnLongClick: true),
      )),
    ],
  ),
);
```

- Supply finite width and height. `value` sets leaf area, `metric` sets color, and a node's explicit ARGB `color` takes precedence.
- A group header opens that group. A cell tap selects its leaf. `HeatmapBackScope` lets the Android system Back action navigate up while a group is open. The toolbar and breadcrumb controls also work on iOS.
- Call `heatmap.updateRoot(nextRoot)` with fresh data. For the same root ID, valid navigation and selection paths are preserved.
- Use `toDisplayTree` to sort and combine small children into an Others cell. Use `toDisplayTreeWithSources` to look up the original nodes by `heatmap.selectionPath`.
- Pass a `logoBuilder` if your app loads images, a `cellBuilder` to render custom cells, or a `tooltipBuilder` for custom detail content. Default cells announce the label, source value, metric, and selection state even when visual text is hidden.

## Run the example and tests

From this package directory, run:

```sh
flutter pub get
flutter analyze
flutter test
cd example
flutter create --platforms=android,ios --no-overwrite .
flutter run -d <device-id>
```

The tests cover Kotlin layout fixture parity, ARGB interpolation, aggregation, refresh-safe state, and mobile widget interaction. Text sizing uses Flutter's renderer and system text scaling.
