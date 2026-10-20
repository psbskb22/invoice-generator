import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/documents/pdf/document_pdf.dart';
import 'package:invoice_generator/features/documents/pdf/pdf_template.dart';
import 'package:invoice_generator/features/documents/pdf/printable_document.dart';
import 'package:invoice_generator/features/documents/pdf/sample_document.dart';

import 'printable_document_test.dart' show business, document;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<int> pages(PrintableDocument p) async {
    final pdf = await DocumentPdf.document(p);
    final bytes = await pdf.save();
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    return pdf.document.pdfPageList.pages.length;
  }

  for (final template in PdfTemplate.values) {
    group(template.label, () {
      test('lays out a sample invoice on one page', () async {
        final p = PrintableDocument.of(
          sampleInvoice(business, today: DateTime(2026, 10, 21)),
          business,
          template: template,
        );
        expect(await pages(p), 1);
      });

      test('continues long invoices on more pages', () async {
        final p = PrintableDocument.of(
          document(
            lines: [
              for (var i = 0; i < 80; i++)
                DocumentLine(
                  id: 'l$i',
                  description: 'Part $i',
                  hsnSac: '8473',
                  ratePaise: 1000 + i,
                ),
            ],
          ),
          business,
          template: template,
        );
        expect(await pages(p), greaterThan(1));
      });

      test('copes with a draft that has no lines or customer', () async {
        final p = PrintableDocument.of(
          Document(
            id: 'd',
            type: DocumentType.invoice,
            issueDate: DateTime.utc(2026, 10, 21),
            createdAt: DateTime(2026),
          ),
          business,
          template: template,
        );
        expect(await pages(p), 1);
      });
    });
  }
}
