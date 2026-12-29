import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lightroom-style edge-to-edge Justified Photo Grid ("Kisi Rata kiri-kanan").
///
/// Packs portrait and landscape photos into neat full-width rows (2–3 items per row)
/// preserving each photo's true aspect ratio with zero awkward vertical gaps,
/// matching the user's reference layout.
class FremJustifiedPhotoGrid<T> extends StatelessWidget {
  const FremJustifiedPhotoGrid({
    required this.items,
    required this.aspectRatioOf,
    required this.itemBuilder,
    this.targetRowHeight = 148,
    this.minRowHeight = 104,
    this.maxRowHeight = 205,
    this.spacing = 3.0,
    this.padding = EdgeInsets.zero,
    this.shrinkWrap = false,
    this.physics,
    super.key,
  });

  final List<T> items;
  final double Function(T item) aspectRatioOf;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final double targetRowHeight;
  final double minRowHeight;
  final double maxRowHeight;
  final double spacing;
  final EdgeInsetsGeometry padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  List<List<({T item, int index, double aspect})>> _computeRows(
    double availableWidth,
  ) {
    final rows = <List<({T item, int index, double aspect})>>[];
    if (items.isEmpty || availableWidth <= 20) return rows;

    var currentRow = <({T item, int index, double aspect})>[];
    var sumAspect = 0.0;

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final aspect = aspectRatioOf(item).clamp(0.55, 2.0);
      currentRow.add((item: item, index: i, aspect: aspect));
      sumAspect += aspect;

      final rowGapTotal = spacing * (currentRow.length - 1);
      final impliedHeight = (availableWidth - rowGapTotal) / sumAspect;

      if (impliedHeight <= targetRowHeight || currentRow.length >= 3) {
        rows.add(currentRow);
        currentRow = [];
        sumAspect = 0.0;
      }
    }
    if (currentRow.isNotEmpty) {
      rows.add(currentRow);
    }
    return rows;
  }

  Widget _buildRowWidget(
    BuildContext context,
    List<({T item, int index, double aspect})> row,
    double availableWidth, {
    required bool isLastRow,
  }) {
    final gapTotal = spacing * (row.length - 1);
    final sumAspect = row.fold<double>(0.0, (acc, e) => acc + e.aspect);
    var rowHeight = (availableWidth - gapTotal) / math.max(0.1, sumAspect);

    // Prevent a lone portrait photo on the last row from stretching overly tall
    final fillFullWidth = !(isLastRow && row.length == 1 && rowHeight > maxRowHeight);
    rowHeight = rowHeight.clamp(minRowHeight, maxRowHeight);

    return SizedBox(
      height: rowHeight,
      child: Row(
        children: [
          for (var j = 0; j < row.length; j++) ...[
            if (j > 0) SizedBox(width: spacing),
            if (fillFullWidth)
              Expanded(
                flex: math.max(10, (row[j].aspect * 100).round()),
                child: SizedBox.expand(
                  child: itemBuilder(context, row[j].item, row[j].index),
                ),
              )
            else
              SizedBox(
                width: math.min(availableWidth, rowHeight * row[j].aspect),
                height: rowHeight,
                child: itemBuilder(context, row[j].item, row[j].index),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final resolved = padding.resolve(Directionality.of(context));
        final availW =
            math.max(40.0, constraints.maxWidth - resolved.horizontal);
        final rows = _computeRows(availW);

        if (shrinkWrap) {
          return Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0) SizedBox(height: spacing),
                  _buildRowWidget(
                    context,
                    rows[r],
                    availW,
                    isLastRow: r == rows.length - 1,
                  ),
                ],
              ],
            ),
          );
        }

        return ListView.separated(
          padding: padding,
          physics: physics,
          itemCount: rows.length,
          separatorBuilder: (_, _) => SizedBox(height: spacing),
          itemBuilder: (context, r) => _buildRowWidget(
            context,
            rows[r],
            availW,
            isLastRow: r == rows.length - 1,
          ),
        );
      },
    );
  }
}
