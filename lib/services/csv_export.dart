import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/security/security_service.dart';
import '../widgets/glass/glass.dart';

/// Builds RFC 4180 CSV with spreadsheet formula-injection protection (CWE-1236):
/// fields starting with =, +, -, @, tab, or CR (other than pure numbers) are
/// prefixed with an apostrophe; commas/quotes/line breaks are quoted with CRLF.
String toCsv(List<String> header, Iterable<List<Object?>> rows) {
  String cell(Object? v) {
    final raw = v == null ? '' : '$v';
    final text = SecurityService.neutralizeCsvFormula(raw);
    final needsQuotes = text.contains(RegExp(r'[",\r\n]')) || text.trim() != text;
    return needsQuotes ? '"${text.replaceAll('"', '""')}"' : text;
  }

  final lines = [header, ...rows].map((r) => r.map(cell).join(','));
  return '${lines.join('\r\n')}\r\n';
}

/// Lets the user save the table as a .csv file or copy it to the clipboard.
Future<void> exportCsv(
  BuildContext context, {
  required String title,
  required String fileName,
  required List<String> header,
  required List<List<Object?>> rows,
}) async {
  final csv = toCsv(header, rows);
  final choice = await showGlassSheet<String>(
    context,
    title: 'Export $title',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${rows.length} row${rows.length == 1 ? '' : 's'} · opens in Excel, Google Sheets or Numbers',
          style: TextStyle(fontSize: 13, color: Glass.muted(sheet)),
        ),
        const SizedBox(height: 16),
        GlassButton(
          label: 'Save CSV file',
          icon: Icons.download_rounded,
          onPressed: () => Navigator.pop(sheet, 'save'),
        ),
        const SizedBox(height: 10),
        GlassButton(
          label: 'Copy to clipboard',
          icon: Icons.copy_rounded,
          secondary: true,
          onPressed: () => Navigator.pop(sheet, 'copy'),
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;

  if (choice == 'save') {
    try {
      // UTF-8 with BOM so Excel shows non-English names correctly.
      final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
      final saved = await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: 'text/csv');
      if (saved != null && context.mounted) showGlassToast(context, '$title saved');
      return;
    } catch (_) {
      // Saving is not available here: fall through to the clipboard.
    }
  }
  await Clipboard.setData(ClipboardData(text: csv));
  if (context.mounted) {
    showGlassToast(context, choice == 'save' ? 'Saving is not available here, copied instead' : '$title copied');
  }
}
