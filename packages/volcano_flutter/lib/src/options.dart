// Copyright (C) 2023, 2026 taewooyo
// SPDX-License-Identifier: Apache-2.0

import 'package:flutter/widgets.dart';

typedef HeatmapFormatter = String Function(double value);

String signedHeatmapMetric(double value) =>
    '${value > 0 ? '+' : ''}${plainHeatmapValue(value)}';

String percentageHeatmapMetric(double value) {
  final hundredths = (value * 100 + 0.5).floor();
  final magnitude = hundredths.abs();
  final sign = hundredths > 0 ? '+' : (hundredths < 0 ? '-' : '');
  return '$sign${magnitude ~/ 100}.${(magnitude % 100).toString().padLeft(2, '0')}%';
}

/// Keeps the decimal point for whole numbers on Dart web as well.
String plainHeatmapValue(double value) {
  final text = value.toString();
  return value.isFinite && !text.contains('.') && !text.contains('e')
      ? '$text.0'
      : text;
}

final class HeatmapDisplayPolicy {
  const HeatmapDisplayPolicy({
    this.hideContentBelow = 16,
    this.showMetricAbove = 40,
    this.showLabelAbove = 48,
    this.cellContentPadding = 6,
    this.adaptiveContent = true,
    this.metricFormatter = signedHeatmapMetric,
  }) : assert(cellContentPadding >= 0);

  final double hideContentBelow;
  final double showMetricAbove;
  final double showLabelAbove;
  final double cellContentPadding;
  final bool adaptiveContent;
  final HeatmapFormatter metricFormatter;
}

final class HeatmapStyle {
  const HeatmapStyle({
    this.borderColor = const Color(0xFFFFFFFF),
    this.groupHeaderColor = const Color(0xFFFFFFFF),
    this.groupHeaderTextColor = const Color(0xFF252525),
    this.selectedBorderColor = const Color(0xFF0F172A),
    this.leafTextColor = const Color(0xFFFFFFFF),
  });

  final Color borderColor;
  final Color groupHeaderColor;
  final Color groupHeaderTextColor;
  final Color selectedBorderColor;
  final Color leafTextColor;
}

final class HeatmapInteraction {
  const HeatmapInteraction({
    this.drillDownOnGroupClick = true,
    this.selectLeafOnClick = true,
    this.showTooltipOnLongClick = false,
    this.tooltipDuration = const Duration(seconds: 2),
    this.showTooltipOnHover = false,
    this.tooltipHoverDelay = const Duration(milliseconds: 400),
  });

  final bool drillDownOnGroupClick;
  final bool selectLeafOnClick;
  final bool showTooltipOnLongClick;
  final Duration tooltipDuration;
  final bool showTooltipOnHover;
  final Duration tooltipHoverDelay;
}

final class HeatmapMotion {
  const HeatmapMotion({
    this.enabled = true,
    this.duration = const Duration(milliseconds: 180),
    this.initialScale = 0.98,
    this.pressScale = 0.97,
    this.pressedAlpha = 0.92,
    this.pressDuration = const Duration(milliseconds: 90),
  }) : assert(initialScale > 0 && initialScale <= 1),
       assert(pressScale > 0 && pressScale <= 1),
       assert(pressedAlpha > 0 && pressedAlpha <= 1);

  final bool enabled;
  final Duration duration;
  final double initialScale;
  final double pressScale;
  final double pressedAlpha;
  final Duration pressDuration;
}

final class HeatmapLabels {
  const HeatmapLabels({
    this.noData = 'No data',
    this.selected = 'Selected',
    this.notSelected = 'Not selected',
    this.currentGroup = 'Current group',
    this.openGroup = 'Open group',
    this.navigate = 'Navigate to',
    this.showDetails = 'Show details',
    this.metric = 'metric',
    this.back = 'Back',
    this.value = 'value',
  });

  final String noData;
  final String selected;
  final String notSelected;
  final String currentGroup;
  final String openGroup;
  final String navigate;
  final String showDetails;
  final String metric;
  final String back;
  final String value;
}
