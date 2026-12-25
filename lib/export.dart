import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'store.dart';

/// First row is the header.
List<List<String>> tableFor(String module) {
  final cols = store.fields(module).where((f) => !f.endsWith(':p')).map((f) => f.split(':').first).toList();
  return [
    ['Date', ...cols, 'Entered by'],
    for (final r in store.records(module))
      ['${r['date']}', for (final c in cols) '${r['values'][c] ?? ''}', '${r['by'] ?? ''}'],
  ];
}

Future<void> export(String title, List<List<String>> rows, String type) async {
  late List<int> bytes;
  const company = 'Ibrahim Poultry Management System';
  if (type == 'pdf') {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      build: (_) => [
        pw.Header(text: '$company: $title'),
        pw.TableHelper.fromTextArray(data: rows, cellStyle: const pw.TextStyle(fontSize: 8)),
      ],
    ));
    bytes = await doc.save();
  } else if (type == 'xlsx') {
    final book = Excel.createExcel();
    final sheet = book['Sheet1'];
    for (final row in rows) {
      sheet.appendRow(row.map((c) => TextCellValue(c)).toList());
    }
    bytes = book.encode()!;
  } else {
    bytes = _docx('$company: $title', rows);
  }
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.$type');
  await file.writeAsBytes(bytes);
  await Share.shareXFiles([XFile(file.path)], subject: title);
}

List<int> _docx(String title, List<List<String>> rows) {
  String esc(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);
  String p(String s) => '<w:p><w:r><w:t xml:space="preserve">${esc(s)}</w:t></w:r></w:p>';
  final borders = ['top', 'left', 'bottom', 'right', 'insideH', 'insideV']
      .map((e) => '<w:$e w:val="single" w:sz="4"/>')
      .join();
  final body = rows.map((r) => '<w:tr>${r.map((c) => '<w:tc>${p(c)}</w:tc>').join()}</w:tr>').join();
  const x = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final files = {
    '[Content_Types].xml':
        '$x<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
    '_rels/.rels':
        '$x<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="r1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>',
    'word/document.xml':
        '$x<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>${p(title)}<w:tbl><w:tblPr><w:tblBorders>$borders</w:tblBorders></w:tblPr>$body</w:tbl><w:p/></w:body></w:document>',
  };
  final zip = Archive();
  files.forEach((name, text) {
    final data = utf8.encode(text);
    zip.addFile(ArchiveFile(name, data.length, data));
  });
  return ZipEncoder().encode(zip)!;
}
