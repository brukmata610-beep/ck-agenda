import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show BuildContext;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'core.dart';

const _navyPdf = PdfColor.fromInt(0xFF1B2A6B);
const _orangePdf = PdfColor.fromInt(0xFFFF8C0A);
const _greyPdf = PdfColor.fromInt(0xFF666666);
const _lightPdf = PdfColor.fromInt(0xFFF1F3F9);

String quoteNumberLabel(Map<String, dynamic> q) {
  final n = q['quote_number'];
  if (n == null) return '----';
  return n.toString().padLeft(4, '0');
}

String quoteFileName(Map<String, dynamic> q) {
  final client = str(q['client_name']).replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  return 'Orcamento_${quoteNumberLabel(q)}_$client.pdf';
}

DateTime quoteValidUntil(Map<String, dynamic> q) {
  final v = parseDate(q['valid_until']);
  if (v != null) return v;
  final created = parseDate(q['created_at']) ?? DateTime.now();
  return created.add(const Duration(days: 15));
}

Future<Uint8List> buildQuotePdf(Map<String, dynamic> q) async {
  pw.ImageProvider? logo;
  try {
    final data = await rootBundle.load('assets/logo.png');
    logo = pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {
    logo = null; // sem logo disponível, o PDF sai só com o nome da empresa
  }

  final created = parseDate(q['created_at']) ?? DateTime.now();
  final lines = str(q['description'])
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final total = centsOf(q, 'total_cents');
  final laborOnly = q['labor_only'] == true;
  final notes = str(q['notes']);

  final doc = pw.Document(title: 'Orçamento ${quoteNumberLabel(q)}', author: companyName);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (ctx) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Center(
          child: pw.Text(
            '$companyName  |  $companyPhone  |  CNPJ $companyCnpj  |  Página ${ctx.pageNumber}/${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: _greyPdf),
          ),
        ),
      ),
      build: (ctx) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logo != null) ...[
              pw.SizedBox(width: 64, height: 64, child: pw.Image(logo)),
              pw.SizedBox(width: 14),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    companyName,
                    style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _navyPdf),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text('Telefone: $companyPhone', style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('CNPJ: $companyCnpj', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'ORÇAMENTO',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _orangePdf),
                ),
                pw.Text(
                  'Nº ${quoteNumberLabel(q)}',
                  style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _navyPdf),
                ),
                pw.Text('Data: ${fmtDate(created)}', style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Container(height: 3, color: _orangePdf),
        pw.SizedBox(height: 18),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(color: _lightPdf, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('CLIENTE', style: pw.TextStyle(fontSize: 9, color: _greyPdf, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 3),
              pw.Text(
                str(q['client_name']),
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _navyPdf),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Text(
          'DESCRIÇÃO DOS SERVIÇOS',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navyPdf),
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 1, color: _navyPdf),
        pw.SizedBox(height: 8),
        for (final l in lines)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4, right: 8),
                  child: pw.Container(
                    width: 5,
                    height: 5,
                    decoration: const pw.BoxDecoration(color: _orangePdf, shape: pw.BoxShape.circle),
                  ),
                ),
                pw.Expanded(child: pw.Text(l, style: const pw.TextStyle(fontSize: 11))),
              ],
            ),
          ),
        pw.SizedBox(height: 16),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: _navyPdf, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'VALOR TOTAL',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              ),
              pw.Text(
                formatBrl(total),
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              ),
            ],
          ),
        ),
        if (laborOnly) ...[
          pw.SizedBox(height: 8),
          pw.Text(
            'Valor referente somente à mão de obra. Materiais não incluídos.',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _orangePdf),
          ),
        ],
        if (notes.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'OBSERVAÇÕES',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navyPdf),
          ),
          pw.SizedBox(height: 4),
          pw.Text(notes, style: const pw.TextStyle(fontSize: 10)),
        ],
        pw.SizedBox(height: 18),
        pw.Text(
          'Validade do orçamento: ${fmtDate(quoteValidUntil(q))}',
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );

  return doc.save();
}

Future<void> shareQuotePdf(
  BuildContext context,
  Map<String, dynamic> q,
  Uint8List bytes,
) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${quoteFileName(q)}');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'application/pdf')],
    text:
        'Olá, ${str(q['client_name'])}! Segue o orçamento Nº ${quoteNumberLabel(q)} da $companyName, no valor de ${formatBrl(centsOf(q, 'total_cents'))}.',
  );
}

/// Abre a tela de impressão do Android, onde há a opção "Salvar como PDF".
Future<void> saveQuotePdf(Map<String, dynamic> q, Uint8List bytes) async {
  await Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: quoteFileName(q),
  );
}
