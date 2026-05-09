import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../models/cut_item.dart';

class ExcelService {
  /// Generate a template Excel file for importing cut items
  static Future<String> generateTemplate() async {
    final excel = Excel.createExcel();
    final sheet = excel['Cut Items'];

    // Remove default Sheet1
    excel.delete('Sheet1');

    // Headers
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value =
        TextCellValue('Length (mm)');
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).value =
        TextCellValue('Quantity');

    // Style headers
    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#4472C4'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      horizontalAlign: HorizontalAlign.Center,
    );
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = headerStyle;
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).cellStyle = headerStyle;

    // Set column widths
    sheet.setColumnWidth(0, 20);
    sheet.setColumnWidth(1, 15);

    // Add sample data rows
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value =
        IntCellValue(1500);
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1)).value =
        IntCellValue(4);
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2)).value =
        IntCellValue(2000);
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 2)).value =
        IntCellValue(3);

    final directory = Directory.systemTemp;
    final filePath = '${directory.path}/cutting_template.xlsx';
    final fileBytes = excel.save();
    if (fileBytes != null) {
      await File(filePath).writeAsBytes(fileBytes);
    }
    return filePath;
  }

  /// Import cut items from an Excel file
  static List<CutItem> importFromExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    final items = <CutItem>[];

    // Get the first sheet
    final sheetName = excel.tables.keys.first;
    final sheet = excel.tables[sheetName]!;

    // Skip header row, read data
    for (int i = 1; i < sheet.maxRows; i++) {
      final row = sheet.row(i);
      if (row.isEmpty) continue;

      double? length;
      int? quantity;

      // Parse length (column 0)
      if (row.isNotEmpty && row[0]?.value != null) {
        final val = row[0]!.value;
        if (val is IntCellValue) {
          length = val.value.toDouble();
        } else if (val is DoubleCellValue) {
          length = val.value;
        } else {
          length = double.tryParse(val.toString());
        }
      }

      // Parse quantity (column 1)
      if (row.length > 1 && row[1]?.value != null) {
        final val = row[1]!.value;
        if (val is IntCellValue) {
          quantity = val.value;
        } else if (val is DoubleCellValue) {
          quantity = val.value.toInt();
        } else {
          quantity = int.tryParse(val.toString());
        }
      }

      if (length != null && length > 0 && quantity != null && quantity > 0) {
        items.add(CutItem(length: length, quantity: quantity));
      }
    }

    return items;
  }

  /// Export cutting result to Excel
  static Future<String> exportResult(CuttingResult result) async {
    final excel = Excel.createExcel();

    // --- Summary Sheet ---
    final summarySheet = excel['Summary'];
    excel.delete('Sheet1');

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#4472C4'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      horizontalAlign: HorizontalAlign.Center,
    );

    final labelStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#D9E2F3'),
    );

    // Summary section
    _setCell(summarySheet, 0, 0, TextCellValue('Cutting Plan Summary'), headerStyle);
    _setCell(summarySheet, 0, 1, TextCellValue(''), headerStyle);

    final u = result.unit;
    _setCell(summarySheet, 1, 0, TextCellValue('Bar Length (${u.label})'), labelStyle);
    _setCell(summarySheet, 1, 1, DoubleCellValue(u.fromMm(result.barLength)), null);

    _setCell(summarySheet, 2, 0, TextCellValue('Kerf Width (${u.label})'), labelStyle);
    _setCell(summarySheet, 2, 1, DoubleCellValue(u.fromMm(result.kerfWidth)), null);

    _setCell(summarySheet, 3, 0, TextCellValue('With Bar (ببار)'), labelStyle);
    _setCell(summarySheet, 3, 1, TextCellValue(result.hasBar ? 'Yes (+${u.format(result.barExtra)})' : 'No'), null);

    _setCell(summarySheet, 4, 0, TextCellValue('Total Bars'), labelStyle);
    _setCell(summarySheet, 4, 1, IntCellValue(result.totalBars), null);

    _setCell(summarySheet, 5, 0, TextCellValue('Total Used (${u.label})'), labelStyle);
    _setCell(summarySheet, 5, 1, DoubleCellValue(u.fromMm(result.totalUsed)), null);

    _setCell(summarySheet, 6, 0, TextCellValue('Total Waste (${u.label})'), labelStyle);
    _setCell(summarySheet, 6, 1, DoubleCellValue(u.fromMm(result.totalWaste)), null);

    _setCell(summarySheet, 7, 0, TextCellValue('Waste %'), labelStyle);
    _setCell(summarySheet, 7, 1,
        TextCellValue('${result.wastePercentage.toStringAsFixed(1)}%'), null);

    summarySheet.setColumnWidth(0, 25);
    summarySheet.setColumnWidth(1, 18);

    // --- Input Items Sheet ---
    final inputSheet = excel['Input Items'];
    _setCell(inputSheet, 0, 0, TextCellValue('#'), headerStyle);
    _setCell(inputSheet, 0, 1, TextCellValue('Length (${u.label})'), headerStyle);
    _setCell(inputSheet, 0, 2, TextCellValue('Quantity'), headerStyle);

    for (int i = 0; i < result.originalItems.length; i++) {
      _setCell(inputSheet, i + 1, 0, IntCellValue(i + 1), null);
      _setCell(inputSheet, i + 1, 1,
          DoubleCellValue(u.fromMm(result.originalItems[i].length)), null);
      _setCell(inputSheet, i + 1, 2,
          IntCellValue(result.originalItems[i].quantity), null);
    }

    inputSheet.setColumnWidth(0, 8);
    inputSheet.setColumnWidth(1, 18);
    inputSheet.setColumnWidth(2, 12);

    // --- Cutting Details Sheet ---
    final detailSheet = excel['Cutting Details'];
    _setCell(detailSheet, 0, 0, TextCellValue('Bar #'), headerStyle);
    _setCell(detailSheet, 0, 1, TextCellValue('Cut Lengths (${u.label})'), headerStyle);
    _setCell(detailSheet, 0, 2, TextCellValue('Used (${u.label})'), headerStyle);
    _setCell(detailSheet, 0, 3, TextCellValue('Waste (${u.label})'), headerStyle);
    _setCell(detailSheet, 0, 4, TextCellValue('Usage %'), headerStyle);

    final wasteStyle = CellStyle(
      fontColorHex: ExcelColor.fromHexString('#FF0000'),
    );

    for (int i = 0; i < result.bars.length; i++) {
      final bar = result.bars[i];
      _setCell(detailSheet, i + 1, 0, IntCellValue(bar.barIndex), null);

      final cutLengths =
          bar.cuts.map((c) => u.fromMm(c.length).toStringAsFixed(u == LengthUnit.mm ? 0 : 2)).join(' + ');
      _setCell(detailSheet, i + 1, 1, TextCellValue(cutLengths), null);
      _setCell(
          detailSheet, i + 1, 2, DoubleCellValue(u.fromMm(bar.usedLength)), null);
      _setCell(
          detailSheet, i + 1, 3, DoubleCellValue(u.fromMm(bar.wasteLength)), wasteStyle);
      _setCell(detailSheet, i + 1, 4,
          TextCellValue('${bar.usagePercentage.toStringAsFixed(1)}%'), null);
    }

    detailSheet.setColumnWidth(0, 8);
    detailSheet.setColumnWidth(1, 40);
    detailSheet.setColumnWidth(2, 15);
    detailSheet.setColumnWidth(3, 15);
    detailSheet.setColumnWidth(4, 12);

    final directory = Directory.systemTemp;
    final filePath = '${directory.path}/cutting_plan.xlsx';
    final fileBytes = excel.save();
    if (fileBytes != null) {
      await File(filePath).writeAsBytes(fileBytes);
    }
    return filePath;
  }

  static void _setCell(Sheet sheet, int row, int col, CellValue value,
      CellStyle? style) {
    final cell =
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = value;
    if (style != null) {
      cell.cellStyle = style;
    }
  }
}
