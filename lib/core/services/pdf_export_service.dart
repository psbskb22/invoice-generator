import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import '../../features/company_config/domain/entities/company_entity.dart';
import '../../features/invoice/domain/entities/invoice_entity.dart';
import 'package:intl/intl.dart';

class PdfExportService {
  Future<File> generateInvoicePdf({
    required InvoiceEntity invoice,
    required CompanyEntity company,
  }) async {
    final pdf = pw.Document();
    final dateFormat = DateFormat('dd/MM/yyyy');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header with company info
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        company.name,
                        style: pw.TextStyle(
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#DDA109'),
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      if (company.address != null)
                        pw.Text(
                          company.address!,
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (company.city != null)
                        pw.Text(
                          '${company.city}, ${company.state ?? ''} ${company.pincode ?? ''}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (company.phone != null)
                        pw.Text(
                          'Phone: ${company.phone}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (company.email != null)
                        pw.Text(
                          'Email: ${company.email}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (company.gstNumber != null)
                        pw.Text(
                          'GST: ${company.gstNumber}',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'INVOICE',
                        style: pw.TextStyle(
                          fontSize: 28,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        '#${invoice.invoiceNumber}',
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),

              // Invoice details and customer info
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Bill To:',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        invoice.customerName,
                        style: const pw.TextStyle(fontSize: 12),
                      ),
                      if (invoice.customerAddress != null)
                        pw.Text(
                          invoice.customerAddress!,
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (invoice.customerPhone != null)
                        pw.Text(
                          'Phone: ${invoice.customerPhone}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (invoice.customerEmail != null)
                        pw.Text(
                          'Email: ${invoice.customerEmail}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      if (invoice.customerGstNumber != null)
                        pw.Text(
                          'GST: ${invoice.customerGstNumber}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Invoice Date: ${dateFormat.format(invoice.invoiceDate)}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      if (invoice.dueDate != null)
                        pw.Text(
                          'Due Date: ${dateFormat.format(invoice.dueDate!)}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),

              // Items table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  // Header
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#DDA109'),
                    ),
                    children: [
                      _buildTableCell('Description', isHeader: true),
                      _buildTableCell('Qty', isHeader: true),
                      _buildTableCell('Rate', isHeader: true),
                      _buildTableCell('Discount', isHeader: true),
                      _buildTableCell('Tax', isHeader: true),
                      _buildTableCell('Amount', isHeader: true),
                    ],
                  ),
                  // Items
                  ...invoice.items.map(
                    (item) => pw.TableRow(
                      children: [
                        _buildTableCell(item.description),
                        _buildTableCell(item.quantity.toString()),
                        _buildTableCell('₹${item.rate.toStringAsFixed(2)}'),
                        _buildTableCell(
                          item.discount != null ? '${item.discount}%' : '-',
                        ),
                        _buildTableCell(
                          item.taxPercent != null ? '${item.taxPercent}%' : '-',
                        ),
                        _buildTableCell('₹${item.total.toStringAsFixed(2)}'),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 20),

              // Totals
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      _buildTotalRow('Subtotal:', invoice.subtotal),
                      _buildTotalRow('Discount:', invoice.totalDiscount),
                      _buildTotalRow('Tax:', invoice.totalTax),
                      pw.Divider(),
                      _buildTotalRow(
                        'Grand Total:',
                        invoice.grandTotal,
                        isBold: true,
                      ),
                    ],
                  ),
                ],
              ),

              // Notes and terms
              if (invoice.notes != null) ...[
                pw.SizedBox(height: 20),
                pw.Text(
                  'Notes:',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  invoice.notes!,
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
              if (invoice.termsAndConditions != null) ...[
                pw.SizedBox(height: 10),
                pw.Text(
                  'Terms & Conditions:',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  invoice.termsAndConditions!,
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ],
          );
        },
      ),
    );

    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/invoice_${invoice.invoiceNumber}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  pw.Widget _buildTableCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  pw.Widget _buildTotalRow(String label, double amount, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.SizedBox(width: 100),
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.SizedBox(width: 20),
          pw.Text(
            '₹${amount.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> sharePdf(File file) async {
    await Printing.sharePdf(
      bytes: await file.readAsBytes(),
      filename: file.path.split('/').last,
    );
  }

  Future<void> printPdf(File file) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => file.readAsBytes(),
    );
  }
}
