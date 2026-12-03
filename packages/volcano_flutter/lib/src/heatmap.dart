// Copyright (C) 2023 taewooyo
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

// The SDK's Material library is available on the minimum supported Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'heatmap_core.dart';
import 'heatmap_state.dart';
import 'options.dart';

typedef HeatmapCellBuilder =
    Widget Function(BuildContext context, HeatmapNode node, bool selected);
typedef HeatmapLogoBuilder =
    Widget Function(BuildContext context, HeatmapNode node, double size);
typedef HeatmapTooltipBuilder =
    Widget Function(
      BuildContext context,
      HeatmapNode node,
      VoidCallback dismiss,
    );

final _defaultScale = SignedMetricColorScale();

/// Displays the visible level of [state] in a bounded region.
class Heatmap extends StatefulWidget {
  const Heatmap({
    super.key,
    required this.state,
    this.displayPolicy = const HeatmapDisplayPolicy(),
    this.style = const HeatmapStyle(),
    this.interaction = const HeatmapInteraction(),
    this.motion = const HeatmapMotion(),
    this.labels = const HeatmapLabels(),
    this.valueFormatter = plainHeatmapValue,
    this.colorScale,
    this.cellBuilder,
    this.logoBuilder,
    this.tooltipBuilder,
    this.onGroupClick,
    this.onLeafClick,
    this.onLeafLongClick,
    this.onLeafHover,
  });

  final HeatmapState state;
  final HeatmapDisplayPolicy displayPolicy;
  final HeatmapStyle style;
  final HeatmapInteraction interaction;
  final HeatmapMotion motion;
  final HeatmapLabels labels;
  final HeatmapFormatter valueFormatter;
  final HeatmapColorScale? colorScale;
  final HeatmapCellBuilder? cellBuilder;
  final HeatmapLogoBuilder? logoBuilder;
  final HeatmapTooltipBuilder? tooltipBuilder;
  final ValueChanged<HeatmapNode>? onGroupClick;
  final ValueChanged<HeatmapNode>? onLeafClick;
  final ValueChanged<HeatmapNode>? onLeafLongClick;
  final ValueChanged<HeatmapNode?>? onLeafHover;

  @override
  State<Heatmap> createState() => _HeatmapWidgetState();
}

class _HeatmapWidgetState extends State<Heatmap> {
  Timer? _tooltipTimer;
  Timer? _hoverTimer;
  HeatmapPath? _tooltipPath;
  HeatmapPath? _hoveredPath;
  bool _hoverTooltip = false;
  late (String, HeatmapPath) _level;

  (String, HeatmapPath) get _currentLevel =>
      (widget.state.rootId, widget.state.navigationPath);

  @override
  void initState() {
    super.initState();
    _level = _currentLevel;
    widget.state.addListener(_onStateChange);
  }

  @override
  void didUpdateWidget(Heatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChange);
      widget.state.addListener(_onStateChange);
      _level = _currentLevel;
      _clearTransientState();
    } else if (!widget.interaction.showTooltipOnHover) {
      _hoverTimer?.cancel();
      if (_hoverTooltip) _tooltipPath = null;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChange);
    _clearTransientState();
    super.dispose();
  }

  void _clearTransientState() {
    _tooltipTimer?.cancel();
    _hoverTimer?.cancel();
    _tooltipPath = null;
    _hoveredPath = null;
    _hoverTooltip = false;
  }

  void _onStateChange() {
    setState(() {
      if (_level != _currentLevel) {
        _level = _currentLevel;
        _clearTransientState();
      } else if (_tooltipPath case final path?) {
        if (widget.state.nodeAtPath(path)?.isLeaf != true) {
          _tooltipTimer?.cancel();
          _tooltipPath = null;
        }
      }
    });
  }

  void _dismissTooltip() {
    _tooltipTimer?.cancel();
    setState(() => _tooltipPath = null);
  }

  void _longPress(HeatmapNode node) {
    widget.onLeafLongClick?.call(node);
    if (!widget.interaction.showTooltipOnLongClick) return;
    final path = widget.state.pathOf(node);
    if (path == null) return;
    _hoverTimer?.cancel();
    _tooltipTimer?.cancel();
    setState(() {
      _hoverTooltip = false;
      _tooltipPath = path;
    });
    final duration = widget.interaction.tooltipDuration;
    if (duration > Duration.zero)
      _tooltipTimer = Timer(duration, _dismissTooltip);
  }

  void _hover(HeatmapNode node, bool entered) {
    final path = widget.state.pathOf(node);
    if (path == null) return;
    if (!entered) {
      if (_hoveredPath != path) return;
      _hoveredPath = null;
      _hoverTimer?.cancel();
      if (_hoverTooltip && _tooltipPath == path) _dismissTooltip();
      widget.onLeafHover?.call(null);
      return;
    }
    _hoveredPath = path;
    widget.onLeafHover?.call(node);
    _hoverTimer?.cancel();
    if (!widget.interaction.showTooltipOnHover) return;
    _hoverTimer = Timer(widget.interaction.tooltipHoverDelay, () {
      if (_hoveredPath != path || widget.state.nodeAtPath(path)?.isLeaf != true)
        return;
      _tooltipTimer?.cancel();
      setState(() {
        _hoverTooltip = true;
        _tooltipPath = path;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.state.visibleNode;
    final motion = widget.motion;
    final animate = motion.enabled && !MediaQuery.disableAnimationsOf(context);
    final level = SizedBox.expand(
      key: ValueKey(_level),
      child: visible.layoutValue <= 0
          ? Center(child: Text(widget.labels.noData))
          : _tile(context, visible, showHeader: false, animate: animate),
    );
    final tooltipPath = _tooltipPath;
    final tooltip = tooltipPath == null
        ? null
        : widget.state.nodeAtPath(tooltipPath);

    return Material(
      color: widget.style.borderColor,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (animate)
              AnimatedSwitcher(
                duration: motion.duration,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween(
                      begin: motion.initialScale,
                      end: 1.0,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final child in previous)
                      ExcludeFocus(
                        child: ExcludeSemantics(
                          child: IgnorePointer(child: child),
                        ),
                      ),
                    if (current != null) current,
                  ],
                ),
                child: level,
              )
            else
              level,
            if (tooltip != null) ...[
              if (!_hoverTooltip)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _dismissTooltip,
                  ),
                ),
              Center(
                child: IgnorePointer(
                  ignoring: _hoverTooltip,
                  child:
                      widget.tooltipBuilder?.call(
                        context,
                        tooltip,
                        _dismissTooltip,
                      ) ??
                      _defaultTooltip(tooltip),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    HeatmapNode node, {
    required bool showHeader,
    required bool animate,
  }) {
    if (!node.isLeaf && node.children.any((child) => child.layoutValue > 0)) {
      return _group(node, showHeader, animate);
    }

    final selected = widget.state.isSelected(node);
    final effectiveColor =
        node.color ?? (widget.colorScale ?? _defaultScale.colorOf)(node);
    final child =
        widget.cellBuilder?.call(context, node, selected) ??
        DefaultHeatmapCell(
          node: node,
          selected: selected,
          color: Color(effectiveColor),
          style: widget.style,
          displayPolicy: widget.displayPolicy,
          logoBuilder: widget.logoBuilder,
          animateColor: animate,
        );
    // Compose renders a positive group with no positive children as a static cell.
    if (!node.isLeaf) return Semantics(label: _cellLabel(node), child: child);

    final hoverEnabled =
        widget.interaction.showTooltipOnHover || widget.onLeafHover != null;
    void tap() {
      if (widget.interaction.selectLeafOnClick) widget.state.select(node);
      widget.onLeafClick?.call(node);
    }

    return Semantics(
      label: _cellLabel(node),
      value: selected ? widget.labels.selected : widget.labels.notSelected,
      selected: selected,
      button: true,
      onTap: tap,
      onLongPress: () => _longPress(node),
      onLongPressHint: widget.labels.showDetails,
      child: _HeatmapTarget(
        onTap: tap,
        onLongPress: () => _longPress(node),
        onHover: hoverEnabled ? (entered) => _hover(node, entered) : null,
        highlightColor: hoverEnabled
            ? const Color(0x14FFFFFF)
            : Colors.transparent,
        pressMotion: animate ? widget.motion : null,
        child: widget.cellBuilder == null
            ? ExcludeSemantics(child: child)
            : child,
      ),
    );
  }

  Widget _group(HeatmapNode node, bool showHeader, bool animate) {
    return LayoutBuilder(
      builder: (context, constraints) {
        assert(
          constraints.hasBoundedWidth && constraints.hasBoundedHeight,
          'Heatmap needs a bounded width and height.',
        );
        final ratio = View.of(context).devicePixelRatio;
        final headerStyle = TextStyle(
          fontSize: 12,
          color: widget.style.groupHeaderTextColor,
        );
        final headerHeight = showHeader
            ? _measureText(context, node.label, headerStyle).height
            : 0.0;
        final width = (constraints.maxWidth * ratio).round();
        final height = (constraints.maxHeight * ratio).round();
        final headerPixels = math.min(height, (headerHeight * ratio).ceil());
        final children = layoutHeatmapChildren(
          node,
          width,
          height - headerPixels,
        );
        final rtl = Directionality.of(context) == TextDirection.rtl;

        void drillDown() {
          widget.onGroupClick?.call(node);
          if (widget.interaction.drillDownOnGroupClick)
            widget.state.drillDown(node);
        }

        return Stack(
          children: [
            if (showHeader && headerPixels > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: headerPixels / ratio,
                child: Semantics(
                  label: '${widget.labels.openGroup} ${node.label}',
                  button: true,
                  onTap: drillDown,
                  child: _HeatmapTarget(
                    onTap: drillDown,
                    highlightColor: const Color(0x14000000),
                    child: ColoredBox(
                      color: widget.style.groupHeaderColor,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ExcludeSemantics(
                          child: Text(
                            node.label,
                            style: headerStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            for (final (:node, :rect) in children)
              if (rect.width > 0 && rect.height > 0)
                Positioned(
                  key: ValueKey(node.id),
                  left: rtl ? null : rect.x / ratio,
                  right: rtl ? rect.x / ratio : null,
                  top: (rect.y + headerPixels) / ratio,
                  width: rect.width / ratio,
                  height: rect.height / ratio,
                  child: _tile(
                    context,
                    node,
                    showHeader: true,
                    animate: animate,
                  ),
                ),
          ],
        );
      },
    );
  }

  String _cellLabel(HeatmapNode node) {
    final value = widget.valueFormatter(node.value);
    final metric = node.effectiveMetric;
    return '${node.label}, ${widget.labels.value} $value'
        '${metric == null ? '' : ', ${widget.labels.metric} ${widget.displayPolicy.metricFormatter(metric)}'}';
  }

  Widget _defaultTooltip(HeatmapNode node) {
    final metric = node.effectiveMetric;
    return Material(
      color: const Color(0xEE0F172A),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _dismissTooltip,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${widget.labels.value} ${widget.valueFormatter(node.value)}',
                ),
                if (metric != null)
                  Text(widget.displayPolicy.metricFormatter(metric)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Default adaptive cell with an optional host-provided logo.
class DefaultHeatmapCell extends StatelessWidget {
  const DefaultHeatmapCell({
    super.key,
    required this.node,
    required this.color,
    this.selected = false,
    this.style = const HeatmapStyle(),
    this.displayPolicy = const HeatmapDisplayPolicy(),
    this.logoBuilder,
    this.animateColor = true,
  });

  final HeatmapNode node;
  final Color color;
  final bool selected;
  final HeatmapStyle style;
  final HeatmapDisplayPolicy displayPolicy;
  final HeatmapLogoBuilder? logoBuilder;
  final bool animateColor;

  @override
  Widget build(BuildContext context) {
    final selectedBorder = selected && style.selectedBorderColor.a > 0;
    return AnimatedContainer(
      duration: animateColor
          ? const Duration(milliseconds: 240)
          : Duration.zero,
      decoration: BoxDecoration(color: color),
      foregroundDecoration: BoxDecoration(
        border: Border.all(
          color: selectedBorder ? style.selectedBorderColor : Colors.white,
          width: selectedBorder ? 2 : 0.5,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          if (side < displayPolicy.hideContentBelow)
            return const SizedBox.expand();

          final padding = math.min(
            displayPolicy.cellContentPadding,
            side * 0.12,
          );
          final width = math.max(0.0, constraints.maxWidth - padding * 2);
          final height = math.max(0.0, constraints.maxHeight - padding * 2);
          final logoSize = math.min(side * 0.32, 48.0);
          final logo = logoBuilder;
          final showLogo =
              logo != null &&
              node.imageUrl?.trim().isNotEmpty == true &&
              side >= 72 &&
              logoSize + 4 <= height;
          final availableHeight = height - (showLogo ? logoSize + 4 : 0);
          final labelStyle = TextStyle(
            color: style.leafTextColor,
            fontSize: (side * 0.14).clamp(8.0, 26.0),
            fontWeight: FontWeight.bold,
          );
          final metricStyle = TextStyle(
            color: style.leafTextColor,
            fontSize: (side * 0.12).clamp(8.0, 22.0),
          );
          final labelSize = _measureText(context, node.label, labelStyle);
          final metric = node.effectiveMetric;
          final metricText = metric == null
              ? null
              : displayPolicy.metricFormatter(metric);
          final metricSize = metricText == null
              ? Size.zero
              : _measureText(context, metricText, metricStyle);
          final adaptive = displayPolicy.adaptiveContent;
          final showMetric =
              metricText != null &&
              metricSize.width <= width &&
              metricSize.height <= availableHeight &&
              (adaptive || side >= displayPolicy.showMetricAbove);
          final showLabel =
              labelSize.width <= width &&
              labelSize.height <= availableHeight &&
              (adaptive
                  ? labelSize.height + (showMetric ? metricSize.height : 0) <=
                        availableHeight
                  : side >= displayPolicy.showLabelAbove);

          return Padding(
            padding: EdgeInsets.all(padding),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showLogo) ...[
                    SizedBox.square(
                      dimension: logoSize,
                      child: logo(context, node, logoSize),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (showLabel || showMetric)
                    SizedBox(
                      width: width,
                      height: math.min(
                        availableHeight,
                        (showLabel ? labelSize.height : 0) +
                            (showMetric ? metricSize.height : 0),
                      ),
                      child: Stack(
                        children: [
                          if (showLabel)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              child: _cellText(node.label, labelStyle),
                            ),
                          if (showMetric)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: showLabel ? labelSize.height : 0,
                              child: _cellText(metricText, metricStyle),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _cellText(String text, TextStyle style) => Text(
  text,
  style: style,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  textAlign: TextAlign.center,
);

Size _measureText(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}

class _HeatmapTarget extends StatefulWidget {
  const _HeatmapTarget({
    required this.onTap,
    required this.child,
    required this.highlightColor,
    this.onLongPress,
    this.onHover,
    this.pressMotion,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final Color highlightColor;
  final HeatmapMotion? pressMotion;
  final Widget child;

  @override
  State<_HeatmapTarget> createState() => _HeatmapTargetState();
}

class _HeatmapTargetState extends State<_HeatmapTarget> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final motion = widget.pressMotion;
    return InkWell(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      excludeFromSemantics: true,
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      onHighlightChanged: (value) => setState(() => _pressed = value),
      onFocusChange: (value) => setState(() => _focused = value),
      onHover: (value) {
        setState(() => _hovered = value);
        widget.onHover?.call(value);
      },
      child: AnimatedScale(
        scale: _pressed ? motion?.pressScale ?? 1 : 1,
        duration: motion?.pressDuration ?? Duration.zero,
        child: AnimatedOpacity(
          opacity: _pressed ? motion?.pressedAlpha ?? 1 : 1,
          duration: motion?.pressDuration ?? Duration.zero,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: (_hovered || (_pressed && widget.onLongPress == null))
                  ? widget.highlightColor
                  : null,
              border: _focused
                  ? Border.all(color: Theme.of(context).focusColor, width: 2)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
