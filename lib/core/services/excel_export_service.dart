import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' hide Column;
import '../../features/invoice/domain/entities/invoice_entity.dart';
import 'package:intl/intl.dart';

class ExcelExportService {
  Future<File> exportInvoicesToExcel(List<InvoiceEntity> invoices) async {
    final Workbook workbook = Workbook();
    final Worksheet sheet = workbook.worksheets[0];
    sheet.name = 'Invoices';

    // Set column headers
    final headers = [
      'Invoice Number',
      'Date',
      'Due Date',
      'Customer Name',
      'Customer Email',
      'Customer Phone',
      'Status',
      'Subtotal',
      'Discount',
      'Tax',
      'Grand Total',
    ];

    for (int i = 0; i < headers.length; i++) {
      final cell = sheet.getRangeByIndex(1, i + 1);
      cell.setText(headers[i]);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#DDA109';
      cell.cellStyle.fontColor = '#FFFFFF';
    }

    // Add data rows
    final dateFormat = DateFormat('dd/MM/yyyy');
    for (int i = 0; i < invoices.length; i++) {
      final invoice = invoices[i];
      final row = i + 2;

      sheet.getRangeByIndex(row, 1).setText(invoice.invoiceNumber);
      sheet
          .getRangeByIndex(row, 2)
          .setText(dateFormat.format(invoice.invoiceDate));
      sheet
          .getRangeByIndex(row, 3)
          .setText(
            invoice.dueDate != null ? dateFormat.format(invoice.dueDate!) : '-',
          );
      sheet.getRangeByIndex(row, 4).setText(invoice.customerName);
      sheet.getRangeByIndex(row, 5).setText(invoice.customerEmail ?? '-');
      sheet.getRangeByIndex(row, 6).setText(invoice.customerPhone ?? '-');
      sheet.getRangeByIndex(row, 7).setText(invoice.status);
      sheet.getRangeByIndex(row, 8).setNumber(invoice.subtotal);
      sheet.getRangeByIndex(row, 9).setNumber(invoice.totalDiscount);
      sheet.getRangeByIndex(row, 10).setNumber(invoice.totalTax);
      sheet.getRangeByIndex(row, 11).setNumber(invoice.grandTotal);
    }

    // Auto-fit columns
    for (int i = 1; i <= headers.length; i++) {
      sheet.autoFitColumn(i);
    }

    // Save the workbook
    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/invoices_${DateTime.now().millisecondsSinceEpoch}.xlsx',
    );
    await file.writeAsBytes(bytes);

    return file;
  }

  Future<File> exportInvoiceDetailsToExcel(InvoiceEntity invoice) async {
    final Workbook workbook = Workbook();
    final Worksheet sheet = workbook.worksheets[0];
    sheet.name = 'Invoice Details';

    final dateFormat = DateFormat('dd/MM/yyyy');

    // Invoice header info
    int row = 1;
    _setHeaderCell(sheet, row++, 'Invoice Number:', invoice.invoiceNumber);
    _setHeaderCell(
      sheet,
      row++,
      'Invoice Date:',
      dateFormat.format(invoice.invoiceDate),
    );
    if (invoice.dueDate != null) {
      _setHeaderCell(
        sheet,
        row++,
        'Due Date:',
        dateFormat.format(invoice.dueDate!),
      );
    }
    _setHeaderCell(sheet, row++, 'Status:', invoice.status);

    row++; // Empty row

    // Customer info
    _setHeaderCell(sheet, row++, 'Customer Name:', invoice.customerName);
    if (invoice.customerEmail != null) {
      _setHeaderCell(sheet, row++, 'Customer Email:', invoice.customerEmail!);
    }
    if (invoice.customerPhone != null) {
      _setHeaderCell(sheet, row++, 'Customer Phone:', invoice.customerPhone!);
    }
    if (invoice.customerAddress != null) {
      _setHeaderCell(
        sheet,
        row++,
        'Customer Address:',
        invoice.customerAddress!,
      );
    }

    row += 2; // Empty rows

    // Items table header
    final itemHeaders = [
      'Description',
      'Quantity',
      'Rate',
      'Discount %',
      'Tax %',
      'Amount',
    ];
    for (int i = 0; i < itemHeaders.length; i++) {
      final cell = sheet.getRangeByIndex(row, i + 1);
      cell.setText(itemHeaders[i]);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#DDA109';
      cell.cellStyle.fontColor = '#FFFFFF';
    }
    row++;

    // Items data
    for (final item in invoice.items) {
      sheet.getRangeByIndex(row, 1).setText(item.description);
      sheet.getRangeByIndex(row, 2).setNumber(item.quantity);
      sheet.getRangeByIndex(row, 3).setNumber(item.rate);
      sheet.getRangeByIndex(row, 4).setText(item.discount?.toString() ?? '-');
      sheet.getRangeByIndex(row, 5).setText(item.taxPercent?.toString() ?? '-');
      sheet.getRangeByIndex(row, 6).setNumber(item.total);
      row++;
    }

    row += 2; // Empty rows

    // Totals
    _setHeaderCell(
      sheet,
      row++,
      'Subtotal:',
      invoice.subtotal.toStringAsFixed(2),
    );
    _setHeaderCell(
      sheet,
      row++,
      'Total Discount:',
      invoice.totalDiscount.toStringAsFixed(2),
    );
    _setHeaderCell(
      sheet,
      row++,
      'Total Tax:',
      invoice.totalTax.toStringAsFixed(2),
    );
    _setHeaderCell(
      sheet,
      row++,
      'Grand Total:',
      invoice.grandTotal.toStringAsFixed(2),
    );

    // Auto-fit columns
    for (int i = 1; i <= 6; i++) {
      sheet.autoFitColumn(i);
    }

    // Save the workbook
    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/invoice_${invoice.invoiceNumber}.xlsx',
    );
    await file.writeAsBytes(bytes);

    return file;
  }

  void _setHeaderCell(Worksheet sheet, int row, String label, String value) {
    final labelCell = sheet.getRangeByIndex(row, 1);
    labelCell.setText(label);
    labelCell.cellStyle.bold = true;

    final valueCell = sheet.getRangeByIndex(row, 2);
    valueCell.setText(value);
  }
}
