// Copyright (C) 2023 taewooyo
// SPDX-License-Identifier: Apache-2.0

import 'package:flutter/foundation.dart';

import 'heatmap_core.dart';

/// Owns the visible group and selected leaf. Dispose it when the host is done.
final class HeatmapState extends ChangeNotifier {
  HeatmapState(this._root);

  HeatmapNode _root;
  HeatmapPath _navigationPath = HeatmapPath();
  HeatmapPath? _selectionPath;
  HeatmapNode? _selectedNode;

  HeatmapPath get navigationPath => _navigationPath;
  HeatmapPath? get selectionPath => _selectionPath;
  HeatmapNode? get selectedNode => _selectedNode;
  String? get selectedId => _selectedNode?.id;
  HeatmapNode get visibleNode => _root.resolve(_navigationPath);
  bool get canNavigateUp => _navigationPath.nodeIds.isNotEmpty;
  String get rootId => _root.id;

  List<HeatmapNode> get breadcrumbs {
    final result = [_root];
    for (final id in _navigationPath.nodeIds) {
      result.add(result.last.childById(id)!);
    }
    return List.unmodifiable(result);
  }

  /// Preserves valid paths when refreshed data has the same root ID.
  void updateRoot(HeatmapNode root) {
    if (_sameTree(root, _root)) return;
    final sameRoot = _root.id == root.id;
    _root = root;
    final validIds = <String>[];
    var current = root;
    if (sameRoot) {
      for (final id in _navigationPath.nodeIds) {
        final child = current.childById(id);
        if (child == null || child.isLeaf) break;
        validIds.add(id);
        current = child;
      }
    }
    _navigationPath = HeatmapPath(validIds);
    final selectedPath = _selectionPath;
    final selected = sameRoot && selectedPath != null
        ? nodeAtPath(selectedPath)
        : null;
    _selectedNode = selected?.isLeaf == true ? selected : null;
    if (_selectedNode == null) _selectionPath = null;
    notifyListeners();
  }

  HeatmapNode? nodeAtPath(HeatmapPath path) {
    HeatmapNode? current = _root;
    for (final id in path.nodeIds) {
      current = current?.childById(id);
      if (current == null) return null;
    }
    return current;
  }

  /// Opens a group by its full path, including when IDs repeat across branches.
  bool navigateToPath(HeatmapPath path) {
    if (_navigationPath == path) return false;
    final target = nodeAtPath(path);
    if (target == null || (target.isLeaf && path.nodeIds.isNotEmpty))
      return false;
    _navigationPath = path;
    notifyListeners();
    return true;
  }

  bool drillDown(HeatmapNode node) {
    if (node.isLeaf) return false;
    final path = pathOf(node);
    return path != null && navigateToPath(path);
  }

  bool drillDownById(String nodeId) {
    final group = visibleNode.childById(nodeId);
    if (group == null || group.isLeaf) return false;
    return navigateToPath(HeatmapPath([..._navigationPath.nodeIds, nodeId]));
  }

  bool navigateUp() => navigateToBreadcrumb(_navigationPath.nodeIds.length - 1);

  bool navigateToBreadcrumb(int index) {
    if (index < 0 || index >= _navigationPath.nodeIds.length) return false;
    return navigateToPath(HeatmapPath(_navigationPath.nodeIds.take(index)));
  }

  bool navigateTo(String nodeId) =>
      navigateToBreadcrumb(breadcrumbs.indexWhere((node) => node.id == nodeId));

  void reset() => navigateToPath(HeatmapPath());

  void select(HeatmapNode node) {
    if (!node.isLeaf || isSelected(node)) return;
    final path = pathOf(node);
    if (path == null) return;
    _selectionPath = path;
    _selectedNode = node;
    notifyListeners();
  }

  bool isSelected(HeatmapNode node) => identical(_selectedNode, node);

  void clearSelection() {
    if (_selectionPath == null) return;
    _selectionPath = null;
    _selectedNode = null;
    notifyListeners();
  }

  HeatmapPath? pathOf(HeatmapNode target) {
    if (identical(_root, target)) return HeatmapPath();
    final stack = [_root.children.iterator];
    final path = <String>[];
    while (stack.isNotEmpty) {
      final children = stack.last;
      if (!children.moveNext()) {
        stack.removeLast();
        if (path.isNotEmpty) path.removeLast();
        continue;
      }
      final child = children.current;
      if (identical(child, target)) return HeatmapPath([...path, child.id]);
      if (!child.isLeaf) {
        path.add(child.id);
        stack.add(child.children.iterator);
      }
    }
    return null;
  }
}

bool _sameTree(HeatmapNode first, HeatmapNode second) {
  if (identical(first, second)) return true;
  if (first.id != second.id ||
      first.label != second.label ||
      !_sameNumber(first.value, second.value) ||
      !_sameNumber(first.metric, second.metric) ||
      first.color != second.color ||
      first.imageUrl != second.imageUrl ||
      first.children.length != second.children.length)
    return false;
  for (var index = 0; index < first.children.length; index++) {
    if (!_sameTree(first.children[index], second.children[index])) return false;
  }
  return true;
}

bool _sameNumber(double? first, double? second) =>
    first == second && first?.isNegative == second?.isNegative;
