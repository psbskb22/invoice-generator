import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/error/exceptions.dart';
import '../models/invoice_model.dart';

abstract class InvoiceRemoteDataSource {
  Future<InvoiceModel> createInvoice(InvoiceModel invoice);
  Future<InvoiceModel> updateInvoice(InvoiceModel invoice);
  Future<InvoiceModel> getInvoice(String invoiceId);
  Future<List<InvoiceModel>> getInvoices(String userId);
  Future<void> deleteInvoice(String invoiceId);
  Future<String> generateInvoiceNumber(String userId);
}

class InvoiceRemoteDataSourceImpl implements InvoiceRemoteDataSource {
  final FirebaseFirestore firestore;

  InvoiceRemoteDataSourceImpl({required this.firestore});

  @override
  Future<InvoiceModel> createInvoice(InvoiceModel invoice) async {
    try {
      await firestore
          .collection('invoices')
          .doc(invoice.id)
          .set(invoice.toJson());
      return invoice;
    } catch (e) {
      throw ServerException('Failed to create invoice: ${e.toString()}');
    }
  }

  @override
  Future<InvoiceModel> updateInvoice(InvoiceModel invoice) async {
    try {
      await firestore
          .collection('invoices')
          .doc(invoice.id)
          .update(invoice.toJson());
      return invoice;
    } catch (e) {
      throw ServerException('Failed to update invoice: ${e.toString()}');
    }
  }

  @override
  Future<InvoiceModel> getInvoice(String invoiceId) async {
    try {
      final doc = await firestore.collection('invoices').doc(invoiceId).get();

      if (!doc.exists) {
        throw ServerException('Invoice not found');
      }

      return InvoiceModel.fromJson(doc.data()!);
    } catch (e) {
      throw ServerException('Failed to get invoice: ${e.toString()}');
    }
  }

  @override
  Future<List<InvoiceModel>> getInvoices(String userId) async {
    try {
      final querySnapshot = await firestore
          .collection('invoices')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => InvoiceModel.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw ServerException('Failed to get invoices: ${e.toString()}');
    }
  }

  @override
  Future<void> deleteInvoice(String invoiceId) async {
    try {
      await firestore.collection('invoices').doc(invoiceId).delete();
    } catch (e) {
      throw ServerException('Failed to delete invoice: ${e.toString()}');
    }
  }

  @override
  Future<String> generateInvoiceNumber(String userId) async {
    try {
      // Get the count of invoices for this user
      final querySnapshot = await firestore
          .collection('invoices')
          .where('userId', isEqualTo: userId)
          .get();

      final count = querySnapshot.docs.length + 1;
      final year = DateTime.now().year;

      return 'INV-$year-${count.toString().padLeft(4, '0')}';
    } catch (e) {
      throw ServerException(
        'Failed to generate invoice number: ${e.toString()}',
      );
    }
  }
}
