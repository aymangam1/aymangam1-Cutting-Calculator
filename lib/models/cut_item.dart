enum LengthUnit {
  mm,
  cm,
  m;

  String get label {
    switch (this) {
      case LengthUnit.mm:
        return 'mm';
      case LengthUnit.cm:
        return 'cm';
      case LengthUnit.m:
        return 'm';
    }
  }

  /// Convert a value in this unit to mm
  double toMm(double value) {
    switch (this) {
      case LengthUnit.mm:
        return value;
      case LengthUnit.cm:
        return value * 10;
      case LengthUnit.m:
        return value * 1000;
    }
  }

  /// Convert mm to this unit
  double fromMm(double mm) {
    switch (this) {
      case LengthUnit.mm:
        return mm;
      case LengthUnit.cm:
        return mm / 10;
      case LengthUnit.m:
        return mm / 1000;
    }
  }

  /// Format a value in mm using this unit
  String format(double mm) {
    final val = fromMm(mm);
    if (this == LengthUnit.mm) {
      if (val == val.roundToDouble()) {
        return '${val.toInt()} mm';
      }
      return '${val.toStringAsFixed(1)} mm';
    } else if (this == LengthUnit.cm) {
      if (val == val.roundToDouble()) {
        return '${val.toInt()} cm';
      }
      return '${val.toStringAsFixed(1)} cm';
    } else {
      if (val == val.roundToDouble()) {
        return '${val.toInt()} m';
      }
      return '${val.toStringAsFixed(2)} m';
    }
  }

  /// Short format (no space) for bar visualization labels
  String formatShort(double mm) {
    final val = fromMm(mm);
    if (this == LengthUnit.mm) {
      if (val == val.roundToDouble()) {
        return '${val.toInt()}mm';
      }
      return '${val.toStringAsFixed(1)}mm';
    } else if (this == LengthUnit.cm) {
      if (val == val.roundToDouble()) {
        return '${val.toInt()}cm';
      }
      return '${val.toStringAsFixed(1)}cm';
    } else {
      if (val == val.roundToDouble()) {
        return '${val.toInt()}m';
      }
      return '${val.toStringAsFixed(2)}m';
    }
  }
}

class CutItem {
  final double length; // in mm
  final int quantity;

  CutItem({required this.length, required this.quantity});

  @override
  String toString() => 'CutItem(length: $length mm, qty: $quantity)';
}

class CutPiece {
  final double length; // in mm
  final int originalIndex; // which CutItem this came from

  CutPiece({required this.length, required this.originalIndex});
}

class Bar {
  final int barIndex;
  final double totalLength; // in mm
  final double kerfWidth; // saw blade thickness in mm
  final List<CutPiece> cuts;

  // Used length includes kerf between cuts (but not after the last cut)
  double get usedLength {
    if (cuts.isEmpty) return 0;
    final cutsTotal = cuts.fold(0.0, (sum, c) => sum + c.length);
    final kerfsTotal = kerfWidth * cuts.length; // kerf for each cut
    return cutsTotal + kerfsTotal;
  }

  double get wasteLength => totalLength - usedLength;
  double get usagePercentage => (usedLength / totalLength) * 100;

  Bar({
    required this.barIndex,
    required this.totalLength,
    this.kerfWidth = 0,
    List<CutPiece>? cuts,
  }) : cuts = cuts ?? [];

  bool canFit(double length) =>
      (usedLength + length + kerfWidth) <= totalLength;

  void addCut(CutPiece piece) {
    cuts.add(piece);
  }
}

class CuttingResult {
  final List<Bar> bars;
  final double barLength; // in mm
  final double kerfWidth; // in mm
  final bool hasBar;
  final double barExtra; // extra mm added per piece (default 110)
  final LengthUnit unit; // display unit
  final List<CutItem> originalItems;
  final double totalWaste;
  final double totalUsed;
  final int totalBars;

  CuttingResult({
    required this.bars,
    required this.barLength,
    required this.originalItems,
    this.kerfWidth = 0,
    this.hasBar = false,
    this.barExtra = 110,
    this.unit = LengthUnit.mm,
  })  : totalWaste = bars.fold(0.0, (sum, b) => sum + b.wasteLength),
        totalUsed = bars.fold(0.0, (sum, b) => sum + b.usedLength),
        totalBars = bars.length;

  double get wastePercentage =>
      totalBars == 0 ? 0 : (totalWaste / (barLength * totalBars)) * 100;
}
