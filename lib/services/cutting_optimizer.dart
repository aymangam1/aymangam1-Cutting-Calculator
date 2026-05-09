import '../models/cut_item.dart';

class CuttingOptimizer {
  /// Uses Best Fit Decreasing algorithm for 1D bin packing
  /// Accounts for saw blade kerf thickness between each cut
  static CuttingResult optimize({
    required double barLength, // in mm
    required List<CutItem> items,
    double kerfWidth = 7.0, // saw blade thickness in mm
    bool hasBar = false, // add bar extra to each piece
    double barExtra = 110.0, // bar extra mm added to each cut
    LengthUnit unit = LengthUnit.mm, // display unit
  }) {
    // Expand items into individual pieces
    // If hasBar is enabled, each piece length increases by barExtra
    List<CutPiece> pieces = [];
    for (int i = 0; i < items.length; i++) {
      final effectiveLength = hasBar
          ? items[i].length + barExtra
          : items[i].length;
      for (int j = 0; j < items[i].quantity; j++) {
        pieces.add(CutPiece(length: effectiveLength, originalIndex: i));
      }
    }

    // Sort pieces in decreasing order (FFD)
    pieces.sort((a, b) => b.length.compareTo(a.length));

    // Apply Best Fit Decreasing
    List<Bar> bars = [];

    for (var piece in pieces) {
      // Each cut consumes: piece.length + kerfWidth (for the saw cut)
      if (piece.length + kerfWidth > barLength) {
        // Skip pieces longer than the bar (considering kerf)
        continue;
      }

      // Find the bar with the least remaining space that can still fit
      int bestBarIndex = -1;
      double bestRemainingSpace = double.infinity;

      for (int i = 0; i < bars.length; i++) {
        if (bars[i].canFit(piece.length)) {
          double remaining =
              bars[i].totalLength - bars[i].usedLength - piece.length - kerfWidth;
          if (remaining < bestRemainingSpace) {
            bestRemainingSpace = remaining;
            bestBarIndex = i;
          }
        }
      }

      if (bestBarIndex != -1) {
        bars[bestBarIndex].addCut(piece);
      } else {
        // No bar can fit, create a new bar
        Bar newBar = Bar(
          barIndex: bars.length + 1,
          totalLength: barLength,
          kerfWidth: kerfWidth,
        );
        newBar.addCut(piece);
        bars.add(newBar);
      }
    }

    // Re-number bars
    for (int i = 0; i < bars.length; i++) {
      bars[i] = Bar(
        barIndex: i + 1,
        totalLength: bars[i].totalLength,
        kerfWidth: kerfWidth,
        cuts: bars[i].cuts,
      );
    }

    return CuttingResult(
      bars: bars,
      barLength: barLength,
      originalItems: items,
      kerfWidth: kerfWidth,
      hasBar: hasBar,
      barExtra: barExtra,
      unit: unit,
    );
  }
}
