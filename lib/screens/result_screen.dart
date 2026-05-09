import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../models/cut_item.dart';
import '../services/pdf_export_service.dart';
import '../services/excel_service.dart';

class ResultScreen extends StatelessWidget {
  final CuttingResult result;

  const ResultScreen({super.key, required this.result});

  static final List<Color> _colors = [
    Colors.blue.shade300,
    Colors.green.shade300,
    Colors.orange.shade300,
    Colors.purple.shade300,
    Colors.red.shade300,
    Colors.teal.shade300,
    Colors.amber.shade300,
    Colors.cyan.shade300,
    Colors.indigo.shade300,
    Colors.lime.shade300,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cutting Plan',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Export Excel',
            onPressed: () => _exportExcel(context),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
            onPressed: () => _exportPdf(context),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share PDF',
            onPressed: () => _sharePdf(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Card
          _buildSummaryCard(context),

          // Bar list
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: result.bars.length,
              itemBuilder: (context, index) {
                return _buildBarCard(context, result.bars[index]);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'excel',
            onPressed: () => _exportExcel(context),
            tooltip: 'Export Excel',
            child: const Icon(Icons.table_chart),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'pdf',
            onPressed: () => _exportPdf(context),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Export PDF'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _summaryItem(
                context,
                Icons.straighten,
                'Bar Length',
                _formatLength(result.barLength),
              ),
              _summaryItem(
                context,
                Icons.carpenter,
                'Kerf',
                _formatLength(result.kerfWidth),
              ),
              if (result.hasBar)
                _summaryItem(
                  context,
                  Icons.view_column_outlined,
                  'Bar',
                  '+${result.unit.format(result.barExtra)}',
                ),
              _summaryItem(
                context,
                Icons.inventory_2,
                'Total Bars',
                '${result.totalBars}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _summaryItem(
                context,
                Icons.check_circle_outline,
                'Total Used',
                _formatLength(result.totalUsed),
              ),
              _summaryItem(
                context,
                Icons.delete_outline,
                'Total Waste',
                _formatLength(result.totalWaste),
              ),
              _summaryItem(
                context,
                Icons.percent,
                'Waste %',
                '${result.wastePercentage.toStringAsFixed(1)}%',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(
      BuildContext context, IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildBarCard(BuildContext context, Bar bar) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bar header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Bar #${bar.barIndex}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Used: ${bar.usagePercentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: bar.usagePercentage > 90
                        ? Colors.green.shade700
                        : bar.usagePercentage > 70
                            ? Colors.orange.shade700
                            : Colors.red.shade700,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Bar visualization
            Container(
              height: 44,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400, width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
              clipBehavior: Clip.hardEdge,
              child: Row(
                children: [
                  ...bar.cuts.asMap().entries.map((entry) {
                    final ratio = entry.value.length / result.barLength;
                    final colorIndex =
                        entry.value.originalIndex % _colors.length;
                    return Expanded(
                      flex: (ratio * 1000).round(),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _colors[colorIndex],
                          border: Border(
                            right: BorderSide(
                                color: Colors.grey.shade600, width: 0.5),
                          ),
                        ),
                        child: Center(
                          child: FittedBox(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: Text(
                                _formatLengthShort(entry.value.length),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  if (bar.wasteLength > 0)
                    Expanded(
                      flex: (bar.wasteLength / result.barLength * 1000).round(),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                        ),
                        child: CustomPaint(
                          painter: _DiagonalStripePainter(),
                          child: Center(
                            child: FittedBox(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: Text(
                                  _formatLengthShort(bar.wasteLength),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red.shade800,
                                  ),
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

            const SizedBox(height: 8),

            // Cut details
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ...bar.cuts.asMap().entries.map((entry) {
                  final colorIndex =
                      entry.value.originalIndex % _colors.length;
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _colors[colorIndex].withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                          color: _colors[colorIndex], width: 1),
                    ),
                    child: Text(
                      _formatLength(entry.value.length),
                      style: const TextStyle(fontSize: 11),
                    ),
                  );
                }),
                if (bar.wasteLength > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: Text(
                      'Waste: ${_formatLength(bar.wasteLength)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context) async {
    try {
      final pdfData = await PdfExportService.generatePdf(result);

      if (!context.mounted) return;

      await Printing.layoutPdf(
        onLayout: (_) => pdfData,
        name: 'cutting_plan',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sharePdf(BuildContext context) async {
    try {
      final pdfData = await PdfExportService.generatePdf(result);
      final directory = Directory.systemTemp;
      final file = File('${directory.path}/cutting_plan.pdf');
      await file.writeAsBytes(pdfData);

      if (!context.mounted) return;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          title: 'Cutting Plan',
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error sharing PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportExcel(BuildContext context) async {
    try {
      final filePath = await ExcelService.exportResult(result);

      if (!context.mounted) return;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          title: 'Cutting Plan Excel',
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting Excel: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatLength(double mm) {
    return result.unit.format(mm);
  }

  String _formatLengthShort(double mm) {
    return result.unit.formatShort(mm);
  }
}

class _DiagonalStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey.shade500.withValues(alpha: 0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const gap = 6.0;
    for (double i = -size.height; i < size.width + size.height; i += gap) {
      canvas.drawLine(
        Offset(i, size.height),
        Offset(i + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
