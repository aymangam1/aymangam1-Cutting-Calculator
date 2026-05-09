import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/cut_item.dart';

class PdfExportService {
  static final List<PdfColor> _colors = [
    PdfColors.blue300,
    PdfColors.green300,
    PdfColors.orange300,
    PdfColors.purple300,
    PdfColors.red300,
    PdfColors.teal300,
    PdfColors.amber300,
    PdfColors.cyan300,
    PdfColors.indigo300,
    PdfColors.lime300,
  ];

  static Future<Uint8List> generatePdf(CuttingResult result) async {
    final pdf = pw.Document();

    // Split bars into pages (4 bars per page)
    const barsPerPage = 4;
    final totalPages = (result.bars.length / barsPerPage).ceil();

    for (int page = 0; page < totalPages; page++) {
      final startIdx = page * barsPerPage;
      final endIdx = (startIdx + barsPerPage).clamp(0, result.bars.length);
      final pageBars = result.bars.sublist(startIdx, endIdx);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                if (page == 0) ...[
                  pw.Center(
                    child: pw.Text(
                      'Cutting Plan Report',
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Divider(color: PdfColors.blue900, thickness: 2),
                  pw.SizedBox(height: 12),
                  // Summary
                  _buildSummary(result),
                  pw.SizedBox(height: 8),
                  // Input items table
                  _buildInputTable(result),
                  pw.SizedBox(height: 16),
                  pw.Divider(),
                  pw.SizedBox(height: 8),
                ],
                if (page > 0) ...[
                  pw.Text(
                    'Cutting Plan (continued)',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                ],
                // Bar visualizations
                ...pageBars.map((bar) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 12),
                      child: _buildBarVisualization(bar, result.barLength, result.unit),
                    )),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  static pw.Widget _buildSummary(CuttingResult result) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        color: PdfColors.grey100,
      ),
      child: pw.Column(
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _summaryItem('Bar Length', _formatLength(result.barLength, unit: result.unit)),
              _summaryItem('Kerf', _formatLength(result.kerfWidth, unit: result.unit)),
              if (result.hasBar)
                _summaryItem('Bar', '+${result.unit.format(result.barExtra)}'),
              _summaryItem('Total Bars', '${result.totalBars}'),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _summaryItem('Total Used', _formatLength(result.totalUsed, unit: result.unit)),
              _summaryItem('Total Waste', _formatLength(result.totalWaste, unit: result.unit)),
              _summaryItem('Waste %', '${result.wastePercentage.toStringAsFixed(1)}%'),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryItem(String label, String value) {
    return pw.Column(
      children: [
        pw.Text(label,
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        pw.SizedBox(height: 2),
        pw.Text(value,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      ],
    );
  }

  static pw.Widget _buildInputTable(CuttingResult result) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400),
      columnWidths: {
        0: const pw.FlexColumnWidth(1),
        1: const pw.FlexColumnWidth(2),
        2: const pw.FlexColumnWidth(1),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.blue100),
          children: [
            _tableCell('#', isHeader: true),
            _tableCell('Length', isHeader: true),
            _tableCell('Qty', isHeader: true),
          ],
        ),
        ...result.originalItems.asMap().entries.map(
              (e) => pw.TableRow(
                children: [
                  _tableCell('${e.key + 1}'),
                  _tableCell(_formatLength(e.value.length, unit: result.unit)),
                  _tableCell('${e.value.quantity}'),
                ],
              ),
            ),
      ],
    );
  }

  static pw.Widget _tableCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }

  static pw.Widget _buildBarVisualization(Bar bar, double barLength, LengthUnit unit) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Bar #${bar.barIndex}',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'Used: ${bar.usagePercentage.toStringAsFixed(1)}%  |  Waste: ${_formatLength(bar.wasteLength, unit: unit)}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Container(
          height: 30,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1),
          ),
          child: pw.Row(
            children: [
              ...bar.cuts.asMap().entries.map((entry) {
                final ratio = entry.value.length / barLength;
                final colorIndex = entry.value.originalIndex % _colors.length;
                return pw.Expanded(
                  flex: (ratio * 1000).round(),
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      color: _colors[colorIndex],
                      border:
                          pw.Border.all(color: PdfColors.black, width: 0.5),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        _formatLengthShort(entry.value.length, unit: unit),
                        style: const pw.TextStyle(fontSize: 7),
                      ),
                    ),
                  ),
                );
              }),
              if (bar.wasteLength > 0)
                pw.Expanded(
                  flex: (bar.wasteLength / barLength * 1000).round(),
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey300,
                      border:
                          pw.Border.all(color: PdfColors.black, width: 0.5),
                    ),
                    child: pw.Center(
                      child: pw.FittedBox(
                        child: pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 2),
                          child: pw.Text(
                            'Waste: ${_formatLengthShort(bar.wasteLength, unit: unit)}',
                            style: pw.TextStyle(
                              fontSize: 7,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.red800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Cut details below bar
        pw.SizedBox(height: 2),
        pw.Wrap(
          spacing: 8,
          children: bar.cuts.asMap().entries.map((entry) {
            final colorIndex = entry.value.originalIndex % _colors.length;
            return pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Container(
                  width: 8,
                  height: 8,
                  color: _colors[colorIndex],
                ),
                pw.SizedBox(width: 2),
                pw.Text(
                  _formatLength(entry.value.length, unit: unit),
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  static String _formatLength(double mm, {LengthUnit unit = LengthUnit.mm}) {
    return unit.format(mm);
  }

  static String _formatLengthShort(double mm, {LengthUnit unit = LengthUnit.mm}) {
    return unit.formatShort(mm);
  }
}
