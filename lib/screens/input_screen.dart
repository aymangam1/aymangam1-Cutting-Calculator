import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../models/cut_item.dart';
import '../services/cutting_optimizer.dart';
import '../services/excel_service.dart';
import 'result_screen.dart';

class InputScreen extends StatefulWidget {
  const InputScreen({super.key});

  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _formKey = GlobalKey<FormState>();
  final _barLengthController = TextEditingController(text: '6000');
  final _kerfController = TextEditingController(text: '7');
  final _barExtraController = TextEditingController(text: '110');
  bool _hasBar = false;
  LengthUnit _unit = LengthUnit.mm;
  final List<_CutEntry> _cutEntries = [];

  @override
  void initState() {
    super.initState();
    _addNewEntry();
  }

  @override
  void dispose() {
    _barLengthController.dispose();
    _kerfController.dispose();
    _barExtraController.dispose();
    for (var entry in _cutEntries) {
      entry.lengthController.dispose();
      entry.quantityController.dispose();
    }
    super.dispose();
  }

  void _addNewEntry() {
    setState(() {
      _cutEntries.add(_CutEntry(
        lengthController: TextEditingController(),
        quantityController: TextEditingController(text: '1'),
      ));
    });
  }

  void _removeEntry(int index) {
    setState(() {
      _cutEntries[index].lengthController.dispose();
      _cutEntries[index].quantityController.dispose();
      _cutEntries.removeAt(index);
    });
  }

  void _clearAll() {
    setState(() {
      for (var entry in _cutEntries) {
        entry.lengthController.dispose();
        entry.quantityController.dispose();
      }
      _cutEntries.clear();
      _addNewEntry();
    });
  }

  void _calculate() {
    if (!_formKey.currentState!.validate()) return;

    final barLengthInUnit = double.tryParse(_barLengthController.text) ?? 0;
    final kerfInUnit = double.tryParse(_kerfController.text) ?? 0;
    // Convert to mm for calculation
    final barLengthMm = _unit.toMm(barLengthInUnit);
    final kerfMm = _unit.toMm(kerfInUnit);

    if (barLengthMm <= 0) {
      _showError('Please enter a valid bar length');
      return;
    }

    List<CutItem> items = [];
    final barExtraInUnit = _hasBar ? (double.tryParse(_barExtraController.text) ?? 110.0) : 0.0;
    final barExtraMm = _unit.toMm(barExtraInUnit);
    for (var entry in _cutEntries) {
      final lengthInUnit = double.tryParse(entry.lengthController.text);
      final qty = int.tryParse(entry.quantityController.text);
      if (lengthInUnit != null && lengthInUnit > 0 && qty != null && qty > 0) {
        final lengthMm = _unit.toMm(lengthInUnit);
        final effectiveLength = lengthMm + barExtraMm;
        if (effectiveLength + kerfMm > barLengthMm) {
          _showError(
              'Cut $lengthInUnit ${_unit.label}${_hasBar ? ' + $barExtraInUnit ${_unit.label} bar' : ''} + kerf $kerfInUnit ${_unit.label} exceeds bar $barLengthInUnit ${_unit.label}');
          return;
        }
        items.add(CutItem(length: lengthMm, quantity: qty));
      }
    }

    if (items.isEmpty) {
      _showError('Please add at least one cut item');
      return;
    }

    final result = CuttingOptimizer.optimize(
      barLength: barLengthMm,
      items: items,
      kerfWidth: kerfMm,
      hasBar: _hasBar,
      barExtra: barExtraMm,
      unit: _unit,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResultScreen(result: result),
      ),
    );
  }

  void _convertField(TextEditingController controller, LengthUnit from, LengthUnit to) {
    final text = controller.text;
    if (text.isEmpty) return;
    final val = double.tryParse(text);
    if (val == null) return;
    final mm = from.toMm(val);
    final converted = to.fromMm(mm);
    // Format nicely
    if (converted == converted.roundToDouble()) {
      controller.text = converted.toInt().toString();
    } else {
      controller.text = converted.toStringAsFixed(to == LengthUnit.m ? 3 : 1);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _downloadTemplate() async {
    try {
      final filePath = await ExcelService.generateTemplate();
      if (!mounted) return;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          title: 'Cutting Template',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError('Error creating template: $e');
    }
  }

  Future<void> _importFromExcel() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result == null || result.files.isEmpty) return;

      final file = File(result.files.single.path!);
      final bytes = await file.readAsBytes();
      final items = ExcelService.importFromExcel(bytes);

      if (items.isEmpty) {
        _showError('No valid data found in the Excel file');
        return;
      }

      setState(() {
        // Clear existing entries
        for (var entry in _cutEntries) {
          entry.lengthController.dispose();
          entry.quantityController.dispose();
        }
        _cutEntries.clear();

        // Add imported items (Excel values are in mm, convert to current unit)
        for (var item in items) {
          final displayVal = _unit.fromMm(item.length);
          String displayText;
          if (displayVal == displayVal.roundToDouble()) {
            displayText = displayVal.toInt().toString();
          } else {
            displayText = displayVal.toStringAsFixed(_unit == LengthUnit.m ? 3 : 1);
          }
          _cutEntries.add(_CutEntry(
            lengthController: TextEditingController(text: displayText),
            quantityController:
                TextEditingController(text: item.quantity.toString()),
          ));
        }
      });

      _showSuccess('Imported ${items.length} items from Excel');
    } catch (e) {
      _showError('Error importing Excel: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.content_cut, size: 24),
            SizedBox(width: 8),
            Text('Cutting Calculator',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'template':
                  _downloadTemplate();
                  break;
                case 'import':
                  _importFromExcel();
                  break;
                case 'clear':
                  _clearAll();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'template',
                child: ListTile(
                  leading: Icon(Icons.download, color: Colors.blue),
                  title: Text('Download Template'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  leading: Icon(Icons.upload_file, color: Colors.green),
                  title: Text('Import from Excel'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'clear',
                child: ListTile(
                  leading: Icon(Icons.delete_sweep, color: Colors.red),
                  title: Text('Clear All'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // Bar Length & Kerf Section
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Settings',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context)
                          .colorScheme
                          .onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Unit selector
                  SegmentedButton<LengthUnit>(
                    segments: const [
                      ButtonSegment(value: LengthUnit.mm, label: Text('mm')),
                      ButtonSegment(value: LengthUnit.cm, label: Text('cm')),
                      ButtonSegment(value: LengthUnit.m, label: Text('m')),
                    ],
                    selected: {_unit},
                    onSelectionChanged: (selected) {
                      final oldUnit = _unit;
                      final newUnit = selected.first;
                      if (oldUnit == newUnit) return;
                      setState(() {
                        _unit = newUnit;
                        // Convert bar length
                        _convertField(_barLengthController, oldUnit, newUnit);
                        // Convert kerf
                        _convertField(_kerfController, oldUnit, newUnit);
                        // Convert bar extra
                        _convertField(_barExtraController, oldUnit, newUnit);
                        // Convert cut entries
                        for (var entry in _cutEntries) {
                          _convertField(entry.lengthController, oldUnit, newUnit);
                        }
                      });
                    },
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      // Bar Length
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _barLengthController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*')),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Bar Length (${_unit.label})',
                            prefixIcon: const Icon(Icons.straighten),
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Required';
                            }
                            if (double.tryParse(value) == null ||
                                double.parse(value) <= 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Kerf Width
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _kerfController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*')),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Kerf (${_unit.label})',
                            prefixIcon: const Icon(Icons.carpenter),
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Required';
                            }
                            if (double.tryParse(value) == null ||
                                double.parse(value) < 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // With Bar toggle
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _hasBar
                          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _hasBar
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey.shade400,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.view_column_outlined,
                          color: _hasBar
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'With Bar (ببار)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                            ),
                          ),
                        ),
                        if (_hasBar)
                          SizedBox(
                            width: 80,
                            child: TextFormField(
                              controller: _barExtraController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                              ],
                              decoration: InputDecoration(
                                labelText: _unit.label,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        Switch(
                          value: _hasBar,
                          onChanged: (val) => setState(() => _hasBar = val),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Cut Items Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Cut Items (${_cutEntries.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: _importFromExcel,
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: const Text('Import'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addNewEntry,
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Add'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Cut Items List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _cutEntries.length,
                itemBuilder: (context, index) {
                  return _buildCutEntryCard(index);
                },
              ),
            ),

            // Calculate Button
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _calculate,
                    icon: const Icon(Icons.calculate, size: 28),
                    label: const Text(
                      'CALCULATE',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.primary,
                      foregroundColor:
                          Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCutEntryCard(int index) {
    final entry = _cutEntries[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Number badge
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Length field
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: entry.lengthController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Length',
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Required';
                  if (double.tryParse(value) == null ||
                      double.parse(value) <= 0) {
                    return 'Invalid';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 8),
            // Quantity field
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: entry.quantityController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Qty',
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Required';
                  if (int.tryParse(value) == null || int.parse(value) <= 0) {
                    return 'Invalid';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 4),
            // Delete button
            IconButton(
              icon: Icon(Icons.remove_circle_outline,
                  color: Colors.red.shade400),
              onPressed: _cutEntries.length > 1
                  ? () => _removeEntry(index)
                  : null,
              iconSize: 24,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          ],
        ),
      ),
    );
  }
}

class _CutEntry {
  final TextEditingController lengthController;
  final TextEditingController quantityController;

  _CutEntry({
    required this.lengthController,
    required this.quantityController,
  });
}
