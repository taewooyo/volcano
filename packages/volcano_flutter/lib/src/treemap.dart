// Copyright (C) 2023 taewooyo
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

typedef TreemapRect = ({int x, int y, int width, int height});

/// Squarifies positive weights in input order, using the same pixel truncation
/// and row comparison as Volcano's Kotlin layout engine.
List<TreemapRect> measureTreemap(List<double> weights, int width, int height) {
  if (width <= 0 || height <= 0 || weights.isEmpty) return const [];
  final ratio =
      weights.fold(0.0, (sum, weight) => sum + weight) /
      (width.toDouble() * height.toDouble());
  final areas = weights.map((weight) => weight / ratio).toList();
  final rectangles = <TreemapRect>[];
  var widthLeft = width.toDouble();
  var heightLeft = height.toDouble();
  var x = 0.0;
  var y = 0.0;
  var vertical = width > height;

  var start = 0;
  while (start < areas.length) {
    final side = math.min(heightLeft, widthLeft);
    var end = start + 1;
    var sum = areas[start];
    var smallest = sum;
    var largest = sum;
    var worst = _worst(side, sum, smallest, largest);
    while (end < areas.length) {
      final area = areas[end];
      final nextSmallest = math.min(smallest, area);
      final nextLargest = math.max(largest, area);
      final nextWorst = _worst(side, sum + area, nextSmallest, nextLargest);
      if (!(worst > nextWorst || _equal(worst, nextWorst))) break;
      sum += area;
      smallest = nextSmallest;
      largest = nextLargest;
      worst = nextWorst;
      end++;
    }

    final thickness = sum / side;
    var offset = 0.0;
    for (var index = start; index < end; index++) {
      final length = areas[index] / thickness;
      rectangles.add((
        x: _pixel(vertical ? x : x + offset),
        y: _pixel(vertical ? y + offset : y),
        width: _pixel(vertical ? thickness : length),
        height: _pixel(vertical ? length : thickness),
      ));
      offset += length;
    }
    if (vertical) {
      widthLeft -= thickness;
      x += thickness;
      if (!_equal(math.min(heightLeft, widthLeft), heightLeft))
        vertical = false;
    } else {
      heightLeft -= thickness;
      y += thickness;
      if (!_equal(math.min(heightLeft, widthLeft), widthLeft)) vertical = true;
    }
    start = end;
  }
  return rectangles;
}

double _worst(double side, double sum, double smallest, double largest) {
  final sideSquared = side * side;
  final sumSquared = sum * sum;
  return math.max(
    sideSquared * largest / sumSquared,
    sumSquared / (sideSquared * smallest),
  );
}

bool _equal(double a, double b) => (a - b).abs() < 0.00001;

int _pixel(double value) =>
    value.isNaN ? 0 : value.clamp(-2147483648.0, 2147483647.0).truncate();
